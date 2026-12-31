# Holdfast

A voice coach for holds and counted reps. It speaks every rep and every second, waits when you want it to, and works offline. ("Holdfast" is a working name.)

## Run it

```powershell
flutter pub get
flutter run
```

Pick the Android phone or emulator when asked. iOS needs a Mac: `cd ios`, `pod install`, set your team in Xcode, then `flutter run`.

Until you make the voice clips, the phone's own voice reads the same lines.

## Check it

```powershell
dart analyze
flutter test
python -m unittest discover tools/clips
```

## Make the English clips

See [tools/clips/README.md](tools/clips/README.md). In short: set up Kokoro once, run `tools/clips/.kokoro/Scripts/python tools/clips/clips.py generate en`, then `python tools/clips/clips.py check en`. It is free and runs on your computer; Gemini is there as a paid alternative.

## Add Malayalam

No Dart changes are needed.

**Voice**

1. Make `tools/clips/ml.pack.json` and `tools/clips/ml.csv` as described in [tools/clips/README.md](tools/clips/README.md#add-a-language). To keep English numbers with Malayalam coaching, put `"extends": "en"` in the header and leave the number rows out.
2. Run `python tools/clips/clips.py generate ml`, then `python tools/clips/clips.py check ml`. Without clips yet, run `python tools/clips/clips.py manifest ml` and the phone's Malayalam voice reads the lines, if it has one.
3. Register it: add `"ml"` to [assets/voice/index.json](assets/voice/index.json), and `- assets/voice/ml/` under the voice pack comment in [pubspec.yaml](pubspec.yaml).

**Interface**

4. Copy `lib/l10n/app_en.arb` to `lib/l10n/app_ml.arb`. Set `@@locale` to `ml` and `languageName` to the language's own name, then translate the values.
5. For iOS, add `<string>ml</string>` to `CFBundleLocalizations` in `ios/Runner/Info.plist`.
6. Run `flutter pub get`, then the checks above. Both choices now appear in Settings, separately.

## How it is put together

Each feature in `lib/features` has its own `domain` (pure Dart), `data` and `presentation`. `test/architecture_test.dart` enforces the direction of imports.

- **Engine:** `workout/domain/engine`. A state machine on an injected clock. It returns cues such as `CountCue(7)` and knows no words, files or timers.
- **Controller:** `workout/presentation/workout_cubit.dart`. Wakes the engine on time, passes cues to the speaker, and takes every command through `dispatch`. A speech recogniser would call the same method.
- **Voice:** `voice`. A pack's `manifest.json` maps cues to clips and transcripts, and can set its own counting rules and pacing.
- **Background, lock screen, headset:** `workout/data`.
- **Design:** the approved design is [design/preview.html](design/preview.html). Edit `preview.src.html` and rebuild with `design/build_preview.py`.
