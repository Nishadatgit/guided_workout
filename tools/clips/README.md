# Voice clips

Turns a script (`en.csv`) into the clips the app plays. Separate from the app.
Needs Python 3.11+ and ffmpeg, no packages. Run from the project root.

Until clips exist, the app speaks the same text with the phone's own voice.

## Make the English clips

Get a key from [Google AI Studio](https://aistudio.google.com/), then in
PowerShell:

```powershell
$env:GEMINI_API_KEY = "..."
python tools/clips/clips.py generate en --dry-run
python tools/clips/clips.py generate en --only set_1 rep_2 count_7 relax encourage
python tools/clips/clips.py generate en
python tools/clips/clips.py check en
```

The third line is a cheap sample to listen to first. To try another voice, edit
`tts.voice` in `en.pack.json` (or pass `--voice Achird`).

A full run is 168 requests: about 2,000 characters of speech and 10,000 of
delivery notes. Look up the price before running; check your quota too, since a
low daily request limit can stretch the run over several days.

- Running again makes only clips that are missing or whose text, note or voice
  changed. `en.generated.json` remembers this; keep it with the project.
- If a clip is reported as too long or sounds wrong, make another take:
  `generate en --only count_57 --force`. Shorten its text or note if that keeps
  happening.
- Your own recordings work too: save them as `assets/voice/en/<clip_id>.ogg`.
  They are kept unless you use `--force`.
- After editing `en.csv` without generating, run `clips.py manifest en`.

## Files

| File | What it holds |
| --- | --- |
| `<lang>.csv` | `clip_id`, `text`, `delivery_note`. Variants end in `_v2`, `_v3`. |
| `<lang>.pack.json` | Name, language, counting rules, time per line, TTS voice. |
| `assets/voice/<lang>/` | Clips and `manifest.json`. Written by the tool. |

Clips are mono Ogg Vorbis at 24 kHz, trimmed, at -16 LUFS.

## Add a language

For Malayalam:

1. Copy `en.pack.json` to `ml.pack.json`. Set `id` to `ml`, `language` to
   `ml-IN` and `displayName` to the name in Malayalam.
2. Copy `en.csv` to `ml.csv`. Translate `text`; keep `clip_id`, and keep
   `delivery_note` in English. Save as UTF-8.
3. To keep the English numbers, add `"extends": "en"` to the header and delete
   the rows you want to borrow. Without it, every line is needed.
4. If phrases run longer than English, raise the values in `timingsMs`.
5. Run `generate ml`, then `check ml`.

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
