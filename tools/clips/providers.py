"""Text-to-speech providers.

To add one: write a class with an `identity` and a `synthesise`, then register
it in PROVIDERS. Nothing else in the tool knows which service is in use.
"""

import base64
import io
import json
import math
import os
import re
import time
import urllib.error
import urllib.request
import wave
from array import array
from pathlib import Path
from typing import Protocol


class ClipError(Exception):
    """This clip failed; the others are still worth trying."""


class ProviderUnavailable(Exception):
    """No further clip will succeed either: bad key, or quota used up."""


class Provider(Protocol):
    # Everything besides text and note that changes the sound. A clip is made
    # again when this differs from last time.
    identity: str

    def synthesise(self, text: str, delivery_note: str) -> bytes:
        """Return a complete audio file, in any format ffmpeg can read.

        A provider that can speak faster also has `speeds`, the steps to try
        in turn when a line runs over its time, and takes a `speed`.
        """


class WebProvider:
    """Sends requests, retries what may pass, and never shows the key."""

    KEY_VARIABLE: str
    KEY_HEADER: str
    HOPELESS = (401, 403)  # the next clip would get the same answer
    ATTEMPTS = 5
    LONGEST_WAIT = 60

    def _read_key(self):
        key = os.environ.get(self.KEY_VARIABLE, "").strip()
        if not key:
            raise ProviderUnavailable(f"set {self.KEY_VARIABLE} first")
        # http.client would quote a malformed key in its own error message.
        if not (key.isascii() and key.isprintable()):
            raise ProviderUnavailable(f"{self.KEY_VARIABLE} is malformed")
        return key

    def _send(self, url, body=None, read=json.load):
        """POST [body], or GET without one, and return what [read] makes of
        the response."""
        key = self._read_key()
        request = urllib.request.Request(
            url,
            data=None if body is None else json.dumps(body).encode(),
            headers={"Content-Type": "application/json",
                     "User-Agent": "voice-clips", self.KEY_HEADER: key},
        )
        for attempt in range(1, self.ATTEMPTS + 1):
            wait = min(2 ** attempt, self.LONGEST_WAIT)
            try:
                with urllib.request.urlopen(request, timeout=90) as response:
                    return read(response)
            except urllib.error.HTTPError as error:
                detail = error.read().decode(errors="replace")
                summary = self._summary(detail).replace(key, "***")
                message = f"HTTP {error.code}: {summary}"
                if error.code in self.HOPELESS or "API key" in detail:
                    raise ProviderUnavailable(message) from None
                if error.code != 429 and error.code < 500:
                    raise ClipError(message) from None
                out_of_quota = error.code == 429
                wait = self._requested_wait(error.headers, detail) or wait
            except (OSError, ValueError) as error:  # network, or broken JSON
                message, out_of_quota = str(error), False
            if attempt < self.ATTEMPTS:
                self._sleep(min(wait, self.LONGEST_WAIT))
        if out_of_quota:
            raise ProviderUnavailable(message)
        raise ClipError(message)

    @staticmethod
    def _summary(detail):
        try:
            reply = json.loads(detail)
            detail = (reply.get("error") or reply["detail"])["message"]
        except (ValueError, KeyError, TypeError, AttributeError):
            pass
        return str(detail)[:300]

    @staticmethod
    def _requested_wait(headers, detail):
        found = re.search(r'"retryDelay":\s*"([\d.]+)s"', detail)
        value = headers.get("Retry-After") or (found and found[1]) or ""
        try:
            return float(value)
        except ValueError:  # Retry-After may also be a date
            return None


class GeminiProvider(WebProvider):
    """Google Gemini TTS, https://aistudio.google.com/docs/speech-generation"""

    KEY_VARIABLE = "GEMINI_API_KEY"
    KEY_HEADER = "x-goog-api-key"

    def __init__(self, voice=None, model=None,
                 base_url="https://generativelanguage.googleapis.com",
                 sleep=time.sleep):
        self._voice = voice or "Sulafat"
        self._model = model or "gemini-3.8-flash-tts"
        self._url = f"{base_url}/v1beta/interactions"
        self._sleep = sleep
        self.identity = f"gemini/{self._model}/{self._voice}"

    def synthesise(self, text, delivery_note):
        content = {"type": "text", "text": text}
        if delivery_note:
            # Kept out of `text`, so the directions are never read aloud.
            content["annotations"] = [
                {"type": "speech_metadata", "style": delivery_note}
            ]
        reply = self._send(self._url, {
            "model": self._model,
            "input": [{"type": "user_input", "content": [content]}],
            "response_format": {"type": "audio"},
            "generation_config": {"speech_config": [{"voice": self._voice}]},
        })
        audio = [
            part["data"]
            for step in reply.get("steps", [])
            if step.get("type") == "model_output"
            for part in step.get("content", [])
            if part.get("type") == "audio" and part.get("data")
        ]
        if not audio:
            raise ClipError("the reply held no audio")
        return base64.b64decode(audio[-1])


class ElevenLabsProvider(WebProvider):
    """https://elevenlabs.io/docs/api-reference/text-to-speech/convert"""

    KEY_VARIABLE = "ELEVENLABS_API_KEY"
    KEY_HEADER = "xi-api-key"
    HOPELESS = (401, 402, 403, 404)  # 402: no credits, 404: no such voice

    DIRECTED_WORDS = 4
    speeds = (1.0, 1.1, 1.2)  # 1.2 is the fastest it accepts

    def __init__(self, voice=None, model=None,
                 base_url="https://api.elevenlabs.io", sleep=time.sleep):
        self._voice = voice or "George"
        self._model = model or "eleven_v4"
        self._url = base_url
        self._sleep = sleep
        self._voice_id = None
        self.identity = f"elevenlabs/{self._model}/{self._voice}"

    def synthesise(self, text, delivery_note, speed=1.0):
        self._voice_id = self._voice_id or self._find_voice()
        # Only v3 and later take directions; older models read them aloud. On a
        # word or two even v4 performs the note: "Twenty-seven" took 4 seconds.
        directed = (self._model.startswith(("eleven_v3", "eleven_v4"))
                    and len(text.split()) >= self.DIRECTED_WORDS)
        if delivery_note and directed:
            text = f"[{delivery_note}] {text}"
        return self._send(
            f"{self._url}/v1/text-to-speech/{self._voice_id}"
            "?output_format=mp3_44100_128",
            {"text": text, "model_id": self._model,
             "voice_settings": {"speed": speed}},
            read=lambda response: response.read(),
        )

    def _find_voice(self):
        if re.fullmatch(r"[A-Za-z0-9]{20}", self._voice):
            return self._voice  # already an id
        voices = self._send(f"{self._url}/v2/voices?page_size=100")["voices"]
        for voice in voices:
            # Names look like "George - Warm, Captivating Storyteller".
            if voice["name"].lower().split(" - ")[0] == self._voice.lower():
                return voice["voice_id"]
        raise ProviderUnavailable(
            f"no voice called {self._voice} in this account. There are:\n  "
            + "\n  ".join(sorted(v["name"] for v in voices)))


class KokoroProvider:
    """Kokoro-82M, free and on this computer. https://github.com/hexgrad/kokoro

    It has no way to follow a delivery note: the voice alone sets the tone.
    """

    HOME = Path(__file__).resolve().parent / ".kokoro"
    ACCENTS = {"a": "en-us", "b": "en-gb"}  # by the first letter of the voice

    speeds = (1.0, 1.08, 1.16, 1.24, 1.32)

    def __init__(self, voice=None, model=None):
        self._voice = voice or "af_heart"
        self._model = model or "kokoro-v1.0"
        self._engine = None
        self.identity = f"kokoro/{self._model}/{self._voice}"

    def synthesise(self, text, delivery_note, speed=1.0):
        engine = self._engine = self._engine or self._load()
        samples, rate = engine.create(
            text, self._voice, speed, lang=self.ACCENTS[self._voice[0]])
        file = io.BytesIO()
        with wave.open(file, "wb") as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(rate)
            out.writeframes(
                (samples.clip(-1, 1) * 32767).astype("<i2").tobytes())
        return file.getvalue()

    def _load(self):
        if self._voice[0] not in self.ACCENTS:
            raise ProviderUnavailable(f"{self._voice} is not an English voice")
        try:
            from kokoro_onnx import Kokoro
        except ImportError:
            raise ProviderUnavailable(
                "Kokoro is not in this Python. Set it up as the README says, "
                "then use tools/clips/.kokoro/Scripts/python") from None
        model = self.HOME / "model" / f"{self._model}.onnx"
        voices = self.HOME / "model" / "voices-v1.0.bin"
        for path in (model, voices):
            if not path.exists():
                raise ProviderUnavailable(f"{path} is missing, see the README")
        engine = Kokoro(str(model), str(voices))
        if self._voice not in engine.get_voices():
            raise ProviderUnavailable(
                f"no voice called {self._voice}. There are: " + ", ".join(
                    v for v in engine.get_voices() if v[0] in self.ACCENTS))
        return engine


class ToneProvider:
    """Offline beeps wrapped in silence, for trying the pipeline for free."""

    RATE = 24000

    def __init__(self, voice=None, model=None, seconds=None):
        self._seconds = seconds
        self.identity = f"tone/{seconds}"

    def synthesise(self, text, delivery_note):
        seconds = self._seconds or min(0.25 + 0.02 * len(text), 2)
        silence = array("h", [0]) * (self.RATE // 4)
        pitch = 300 + 10 * (sum(text.encode()) % 40)
        tone = array("h", (
            int(3000 * math.sin(2 * math.pi * pitch * i / self.RATE))
            for i in range(int(self.RATE * seconds))
        ))
        file = io.BytesIO()
        with wave.open(file, "wb") as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(self.RATE)
            out.writeframes((silence + tone + silence).tobytes())
        return file.getvalue()


PROVIDERS = {
    "elevenlabs": ElevenLabsProvider,
    "gemini": GeminiProvider,
    "kokoro": KokoroProvider,
    "tone": ToneProvider,
}
