"""Run with: python -m unittest discover tools/clips

Uses generated tones and a local fake server. Never contacts a real service.
"""

import base64
import contextlib
import io
import json
import os
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from unittest import mock

import audio
import clips
from clips import Clip
from providers import (ClipError, ElevenLabsProvider, GeminiProvider,
                       KokoroProvider, ProviderUnavailable, ToneProvider)


def quietly(function, *args, **kwargs):
    """Returns the function's result and what it printed."""
    printed = io.StringIO()
    with contextlib.redirect_stdout(printed):
        result = function(*args, **kwargs)
    return result, printed.getvalue()


class TempFolderTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.out = self.folder / "out"
        self.record = self.folder / "record.json"

    def write_pack(self, lang, rows, **header):
        clips.write_json(self.folder / f"{lang}.pack.json", {
            "id": lang, "language": lang, "displayName": lang, **header})
        (self.folder / f"{lang}.csv").write_text(
            "clip_id,text,delivery_note\n" + "\n".join(rows) + "\n",
            encoding="utf-8")


class EnglishScript(unittest.TestCase):
    def setUp(self):
        self.header = clips.read_header("en")
        self.clips = clips.read_clips("en")

    def test_covers_exactly_what_the_app_can_ask_for(self):
        self.assertEqual({c.line for c in self.clips},
                         set(clips.expected_lines(self.header)))

    def test_expected_lines_follow_the_limits(self):
        lines = clips.expected_lines(self.header)
        for line in ("get_ready", "countdown_3", "set_20", "rep_50",
                     "count_60", "count_110", "workout_complete"):
            self.assertIn(line, lines)
        for line in ("set_21", "rep_51", "count_61", "count_120"):
            self.assertNotIn(line, lines)

    def test_a_pack_that_counts_further_needs_more_clips(self):
        policy = {"countAllUpTo": 120, "thenEvery": 10, "countdownLast": 5}
        self.assertIn("count_119", clips.expected_lines(
            {**self.header, "holdCounting": policy}))

    def test_variants_are_numbered_from_two_and_numbers_have_none(self):
        by_line = {}
        for clip in self.clips:
            by_line.setdefault(clip.line, []).append(clip.id)
        for line, ids in by_line.items():
            self.assertEqual(ids, [line] + [
                f"{line}_v{n}" for n in range(2, len(ids) + 1)])
            if line[-1].isdigit():
                self.assertEqual(len(ids), 1, line)
        self.assertGreaterEqual(len(by_line["encourage"]), 6)

    def test_every_clip_has_a_delivery_note(self):
        self.assertEqual([c.id for c in self.clips if not c.note], [])


class Manifest(TempFolderTest):
    def test_groups_variants_and_leaves_out_tool_settings(self):
        self.write_pack("ml", ["rest,വിശ്രമിക്കൂ,soft", "rest_v2,ശരി,"],
                        extends="en", tts={"voice": "x"})
        quietly(clips.manifest, "ml", self.out, self.folder)
        self.assertEqual(clips.read_json(self.out / "manifest.json"), {
            "id": "ml", "language": "ml", "displayName": "ml",
            "extends": "en",
            "lines": {"rest": [
                {"file": "rest.ogg", "text": "വിശ്രമിക്കൂ"},
                {"file": "rest_v2.ogg", "text": "ശരി"},
            ]},
        })

    def test_two_voices_can_share_a_script(self):
        self.write_pack("xx", ["relax,Relax,soft"])
        clips.write_json(self.folder / "xx_sam.pack.json", {
            "id": "xx_sam", "extends": "xx", "script": "xx"})
        quietly(clips.manifest, "xx_sam", self.out, self.folder)
        self.assertEqual(clips.read_json(self.out / "manifest.json"), {
            "id": "xx_sam", "extends": "xx",
            "lines": {"relax": [{"file": "relax.ogg", "text": "Relax"}]}})

    def test_duplicate_ids_are_refused(self):
        self.write_pack("xx", ["rest,Rest,", "rest,Rest again,"])
        with self.assertRaises(SystemExit):
            clips.read_clips("xx", self.folder)


class Processing(TempFolderTest):
    def test_trims_levels_and_encodes_short_clips(self):
        for seconds in (0.3, 0.6, 2.0):
            with self.subTest(seconds=seconds):
                raw = ToneProvider(seconds=seconds).synthesise("one", "")
                path = self.folder / "clip.ogg"
                length = audio.process(raw, path)
                # Half a second of silence went, and none of the tone.
                self.assertGreaterEqual(length, seconds)
                self.assertLess(length, seconds + 0.1)
                self.assertAlmostEqual(
                    audio.loudness(path), audio.TARGET_LUFS, delta=0.7)

    def test_silence_is_an_error_not_an_empty_clip(self):
        with mock.patch("math.sin", return_value=0):
            raw = ToneProvider(seconds=0.5).synthesise("one", "")
        with self.assertRaises(ClipError):
            audio.process(raw, self.folder / "clip.ogg")


class Generating(TempFolderTest):
    HEADER = {"holdCounting": {}, "timingsMs": {
        "getReady": 1800, "setIntro": 1500, "repIntro": 1300,
        "relax": 1500, "resumeLead": 1200}}

    def setUp(self):
        super().setUp()
        self.write_pack("xx", ["count_1,One,light", "relax,Relax,soft"],
                        **self.HEADER)

    def generate(self, provider=None, **options):
        return quietly(clips.generate, "xx", self.out,
                       provider or ToneProvider(seconds=0.3), self.record,
                       self.folder, **options)

    def test_makes_only_what_changed(self):
        self.assertIn("2 to make", self.generate()[1])
        self.assertIn("0 to make", self.generate()[1])
        self.write_pack("xx", ["count_1,One,light", "relax,Let go,soft"],
                        **self.HEADER)
        self.assertIn("relax: Let go", self.generate(dry_run=True)[1])
        self.assertIn("1 to make", self.generate()[1])
        self.assertIn("2 to make", self.generate(force=True)[1])
        self.assertIn("2 to make", self.generate(  # another voice
            ToneProvider(seconds=0.4), dry_run=True)[1])
        self.assertEqual(sorted(f.name for f in self.out.iterdir()),
                         ["count_1.ogg", "manifest.json", "relax.ogg"])

    def test_keeps_recordings_put_there_by_hand(self):
        self.out.mkdir()
        (self.out / "relax.ogg").write_bytes(b"my own voice")
        self.generate()
        self.assertEqual((self.out / "relax.ogg").read_bytes(),
                         b"my own voice")

    def test_only_and_limit(self):
        self.generate(only=["count_*"])
        self.assertFalse((self.out / "relax.ogg").exists())
        self.assertIn("1 requests",
                      self.generate(limit=1, force=True, dry_run=True)[1])

    def test_one_failure_does_not_lose_the_rest(self):
        provider = ToneProvider(seconds=0.3)
        make = provider.synthesise

        def fail_on_one(text, note):
            if text == "One":
                raise ClipError("refused")
            return make(text, note)

        provider.synthesise = fail_on_one
        code, printed = self.generate(provider)
        self.assertEqual(code, 1)
        self.assertIn("count_1 FAILED: refused", printed)
        self.assertTrue((self.out / "relax.ogg").exists())
        self.assertIn("1 to make", self.generate()[1])

    def test_stops_when_the_provider_is_unavailable(self):
        provider = ToneProvider()
        provider.synthesise = mock.Mock(
            side_effect=ProviderUnavailable("quota"))
        self.assertEqual(self.generate(provider)[0], 1)
        provider.synthesise.assert_called_once()

    def test_warns_about_a_long_count_but_not_a_long_relax(self):
        code, printed = self.generate(ToneProvider(seconds=1.3))
        self.assertEqual(code, 0)
        self.assertIn("WARNING count_1 lasts", printed)
        self.assertNotIn("WARNING relax", printed)

    def test_speaks_faster_only_when_a_line_runs_over(self):
        class Adjustable(ToneProvider):
            speeds = (1.0, 1.25, 1.5)
            asked = []

            def synthesise(self, text, note, speed):
                self.asked.append((text, speed))
                return ToneProvider(seconds=0.8 / speed).synthesise(text, note)

        printed = self.generate(Adjustable())[1]
        self.assertEqual(Adjustable.asked,
                         [("One", 1.0), ("One", 1.25), ("Relax", 1.0)])
        self.assertNotIn("WARNING", printed)

    def test_a_slightly_long_line_is_sped_up_without_asking_again(self):
        provider = ToneProvider(seconds=0.85)
        provider.synthesise = mock.Mock(side_effect=provider.synthesise)
        printed = self.generate(provider, only=["count_1"])[1]
        self.assertNotIn("WARNING", printed)
        self.assertLessEqual(audio.duration(self.out / "count_1.ogg"), 0.8)
        provider.synthesise.assert_called_once()

    def test_tones_cannot_go_into_the_app(self):
        with contextlib.redirect_stderr(io.StringIO()), \
                self.assertRaises(SystemExit):
            clips.main(["generate", "en", "--provider", "tone"])


class Checking(TempFolderTest):
    def test_reports_missing_stray_and_overlong_clips(self):
        self.out.mkdir()
        audio.process(ToneProvider(seconds=1).synthesise("", ""),
                      self.out / "count_1.ogg")
        (self.out / "old.ogg").write_bytes(b"")
        code, printed = quietly(clips.check, "en", self.out)
        self.assertEqual(code, 1)
        self.assertIn("Too long (1):\n  count_1 lasts", printed)
        self.assertIn("Files not in the script (1):\n  old.ogg", printed)
        self.assertIn("  rep_50\n", printed)
        self.assertIn("out of date", printed)
        self.assertNotIn("Lines missing from the script", printed)

    def test_a_pack_may_borrow_lines_from_the_one_it_extends(self):
        for name in ("en.csv", "en.pack.json"):
            (self.folder / name).write_bytes(
                (clips.SCRIPTS / name).read_bytes())
        self.write_pack("ml", ["rest,വിശ്രമിക്കൂ,soft"], extends="en")
        _, printed = quietly(clips.check, "ml", self.out, self.folder)
        self.assertNotIn("Lines missing from the script", printed)


class Kokoro(unittest.TestCase):
    def test_a_missing_install_is_explained(self):
        with mock.patch.dict("sys.modules", {"kokoro_onnx": None}), \
                self.assertRaisesRegex(ProviderUnavailable, "README"):
            KokoroProvider().synthesise("One", "")

    def test_refuses_a_voice_for_another_language(self):
        with self.assertRaisesRegex(ProviderUnavailable, "not an English"):
            KokoroProvider(voice="ff_siwis").synthesise("One", "")


class FakeServer(BaseHTTPRequestHandler):
    replies = []
    requests = []

    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"]))
        self.answer(json.loads(body))

    def do_GET(self):
        self.answer(None)

    def answer(self, body):
        self.requests.append((self.path, self.headers, body))
        status, headers, reply = self.replies.pop(0)
        self.send_response(status)
        for item in headers.items():
            self.send_header(*item)
        self.end_headers()
        self.wfile.write(reply if isinstance(reply, bytes)
                         else json.dumps(reply).encode())

    def log_message(self, *args):
        pass


class WebProviderTest(unittest.TestCase):
    def setUp(self):
        server = HTTPServer(("127.0.0.1", 0), FakeServer)
        threading.Thread(target=server.serve_forever, args=(0.01,),
                         daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        environment = mock.patch.dict(
            os.environ, GEMINI_API_KEY="fake-key",
            ELEVENLABS_API_KEY="fake-key", NO_PROXY="127.0.0.1")
        environment.start()
        self.addCleanup(environment.stop)
        FakeServer.requests.clear()
        self.waits = []
        self.server = {"base_url": f"http://127.0.0.1:{server.server_port}",
                       "sleep": self.waits.append}

    def ask(self, *replies):
        FakeServer.replies[:] = replies
        return self.provider.synthesise("Rep two", "warm, brisk")


class Gemini(WebProviderTest):
    GOOD = (200, {}, {"steps": [
        {"type": "thought"},
        {"type": "model_output", "content": [{
            "type": "audio", "data": base64.b64encode(b"wav").decode()}]},
    ]})

    def setUp(self):
        super().setUp()
        self.provider = GeminiProvider(voice="Kore", **self.server)

    def test_sends_the_documented_request(self):
        self.assertEqual(self.ask(self.GOOD), b"wav")
        path, headers, body = FakeServer.requests[0]
        self.assertEqual(path, "/v1beta/interactions")
        self.assertEqual(headers["x-goog-api-key"], "fake-key")
        self.assertEqual(body, {
            "model": "gemini-3.8-flash-tts",
            "input": [{"type": "user_input", "content": [{
                "type": "text", "text": "Rep two",
                "annotations": [{"type": "speech_metadata",
                                 "style": "warm, brisk"}],
            }]}],
            "response_format": {"type": "audio"},
            "generation_config": {"speech_config": [{"voice": "Kore"}]},
        })

    def test_waits_as_long_as_the_service_asks(self):
        detail = {"error": {"details": [{"retryDelay": "7s"}]}}
        self.ask((429, {"Retry-After": "3"}, {}), (429, {}, detail),
                 (503, {}, {}), self.GOOD)
        self.assertEqual(self.waits, [3, 7, 8])

    def test_used_up_quota_stops_the_run(self):
        with self.assertRaises(ProviderUnavailable):
            self.ask(*[(429, {}, {})] * 5)

    def test_a_refused_clip_is_not_retried(self):
        with self.assertRaisesRegex(ClipError, "too odd"):
            self.ask((400, {}, {"error": {"message": "too odd"}}))
        self.assertEqual(self.waits, [])

    def test_a_bad_key_stops_the_run_and_is_never_shown(self):
        with self.assertRaises(ProviderUnavailable) as caught:
            self.ask((403, {}, {"error": {"message": "fake-key is bad"}}))
        self.assertNotIn("fake-key", str(caught.exception))

    def test_a_missing_key_is_explained(self):
        with mock.patch.dict(os.environ, GEMINI_API_KEY=""), \
                self.assertRaisesRegex(ProviderUnavailable, "GEMINI_API_KEY"):
            self.ask()


class ElevenLabs(WebProviderTest):
    VOICES = (200, {}, {"voices": [
        {"voice_id": "a1", "name": "Sarah - Mature, Reassuring"},
        {"voice_id": "b2", "name": "George - Warm Storyteller"}]})
    GOOD = (200, {}, b"mp3")

    def setUp(self):
        super().setUp()
        self.provider = ElevenLabsProvider(voice="george", **self.server)

    def test_finds_the_voice_once_and_sends_the_documented_request(self):
        self.assertEqual(self.ask(self.VOICES, self.GOOD), b"mp3")
        self.ask(self.GOOD)
        paths = [path for path, _, _ in FakeServer.requests]
        speech = "/v1/text-to-speech/b2?output_format=mp3_44100_128"
        self.assertEqual(paths, ["/v2/voices?page_size=100", speech, speech])
        _, headers, body = FakeServer.requests[1]
        self.assertEqual(headers["xi-api-key"], "fake-key")
        self.assertEqual(body, {
            "text": "Rep two", "model_id": "eleven_v4"})

    def test_directs_sentences_but_not_a_word_or_two(self):
        FakeServer.replies[:] = [self.VOICES, self.GOOD]
        self.provider.synthesise("That was a solid set.", "warm")
        self.assertEqual(FakeServer.requests[1][2]["text"],
                         "[warm] That was a solid set.")

    def test_older_models_are_not_given_directions_to_read_aloud(self):
        self.provider = ElevenLabsProvider(
            voice="x" * 20, model="eleven_multilingual_v2", **self.server)
        FakeServer.replies[:] = [self.GOOD]
        self.provider.synthesise("That was a solid set.", "warm")
        self.assertEqual(FakeServer.requests[0][2]["text"],
                         "That was a solid set.")

    def test_an_unknown_voice_lists_the_choices(self):
        self.provider = ElevenLabsProvider(voice="Nobody", **self.server)
        with self.assertRaisesRegex(ProviderUnavailable, "Sarah - Mature"):
            self.ask(self.VOICES)

    def test_no_credits_stops_the_run_at_once(self):
        with self.assertRaisesRegex(ProviderUnavailable, "out of credits"):
            self.ask(self.VOICES,
                     (402, {}, {"detail": {"message": "out of credits"}}))
        self.assertEqual(self.waits, [])


if __name__ == "__main__":
    unittest.main()
