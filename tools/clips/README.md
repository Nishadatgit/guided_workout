# Voice clips

Turns a script (`en.csv`) into the clips the app plays. Separate from the app.
Needs Python 3.11+ and ffmpeg. Run from the project root.

Until clips exist, the app speaks the same text with the phone's own voice.

## Make the English clips, free

The clips are made on this computer by
[Kokoro](https://github.com/hexgrad/kokoro) (Apache 2.0). Set it up once, in
PowerShell; it takes about 520 MB, all in `tools/clips/.kokoro`:

```powershell
python -m venv tools/clips/.kokoro
tools/clips/.kokoro/Scripts/python -m pip install -r tools/clips/requirements-kokoro.txt
mkdir tools/clips/.kokoro/model
curl.exe -L -o tools/clips/.kokoro/model/kokoro-v1.0.onnx https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx
curl.exe -L -o tools/clips/.kokoro/model/voices-v1.0.bin https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin
```

Then, whenever the script or the voice changes:

```powershell
tools/clips/.kokoro/Scripts/python tools/clips/clips.py generate en
python tools/clips/clips.py check en
```

To change the voice, edit `tts.voice` in `en.pack.json`. Names starting with
`af_` and `am_` are American, female and male; `bf_` and `bm_` are British. To
hear one first, add `--voice bf_emma --only set_1 count_7 relax encourage --out
build/voice-samples/bf_emma`.

Kokoro ignores the delivery notes. A line that runs over its time is spoken a
little faster until it fits.

- Running again makes only clips that are missing or whose text, note or voice
  changed. `en.generated.json` remembers this; keep it with the project.
- A line that runs a little over its time is sped up to fit.
- If a clip is still reported as too long or sounds wrong, make another take:
  `generate en --only count_57 --force`. Shorten its text or note if that keeps
  happening.
- Your own recordings work too: save them as `assets/voice/en/<clip_id>.ogg`.
  They are kept unless you use `--force`.
- After editing `en.csv` without generating, run `clips.py manifest en`.

## Use Gemini instead, paid

Google's voices do follow the delivery notes. Get a key from
[Google AI Studio](https://aistudio.google.com/), then:

```powershell
$env:GEMINI_API_KEY = "..."
python tools/clips/clips.py generate en --provider gemini --dry-run
python tools/clips/clips.py generate en --provider gemini --voice Sulafat
```

A full run is 168 requests: about 2,000 characters of speech and 10,000 of
delivery notes. Look up the price and your daily request limit first.

## Use ElevenLabs instead

Its newest model follows the delivery notes too; they are sent only with lines
of four words or more, as it overacts shorter ones. The free plan is for
non-commercial use; read its terms before sharing the clips. Make a key in the
ElevenLabs dashboard with access to text to speech and to reading voices, then:

```powershell
$env:ELEVENLABS_API_KEY = Read-Host "Paste your ElevenLabs key"
python tools/clips/clips.py generate en --provider elevenlabs --voice George
```

`--voice` takes a name from your account or a voice id. The free plan allows only
the built-in voices, not ones added from the library. An unknown name lists
the ones you have.

## Files

| File | What it holds |
| --- | --- |
| `<lang>.csv` | `clip_id`, `text`, `delivery_note`. Variants end in `_v2`, `_v3`. |
| `<lang>.pack.json` | Name, language, counting rules, time per line, TTS voice. |
| `assets/voice/<lang>/` | Clips and `manifest.json`. Written by the tool. |

Clips are mono Ogg Vorbis at 24 kHz, trimmed, at -16 LUFS.

## Add another voice for a language

As `en_sarah.pack.json` does: give the header its own `id` and `displayName`,
`"script": "en"` to read the same lines, `"extends": "en"` for the same timing,
and its own `tts`. Then run `generate en_sarah` and register the pack as below.
The first pack in `assets/voice/index.json` is the one the app starts with.

Sarah's clips are not in the repository, since they were made on ElevenLabs'
free plan. Make your own with that command.

## Add a language

For Malayalam:

1. Copy `en.pack.json` to `ml.pack.json`. Set `id` to `ml`, `language` to
   `ml-IN` and `displayName` to the name in Malayalam.
2. Copy `en.csv` to `ml.csv`. Translate `text`; keep `clip_id`, and keep
   `delivery_note` in English. Save as UTF-8.
3. To keep the English numbers, add `"extends": "en"` to the header and delete
   the rows you want to borrow. Without it, every line is needed.
4. If phrases run longer than English, raise the values in `timingsMs`.
5. Set `tts` to a provider that speaks Malayalam, such as `gemini`. Kokoro does
   not, and is set up here for English only.
6. Run `generate ml`, then `check ml`.

The app must also register the pack: add `ml` to `assets/voice/index.json` and
`assets/voice/ml/` to the assets in `pubspec.yaml`.

## Use another provider

Write a class in `providers.py` with an `identity` and a
`synthesise(text, delivery_note)` that returns audio bytes, add it to
`PROVIDERS`, and set `tts.provider` in the header (or pass `--provider`).

## Test

```
python -m unittest discover tools/clips
python tools/clips/clips.py generate en --provider tone --out some/temp/folder
```

Both are offline. The second makes beeps.
