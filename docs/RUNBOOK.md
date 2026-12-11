# Runbook

## Prerequisites

Flutter 3.44.x (Dart 3.12), Android SDK (for APKs), Xcode (for iOS, not yet exercised). Python 3 only if you
regenerate scenes (`tools/generate_scenes.py`).

## Check before every commit

```bash
flutter pub get
flutter analyze      # expect: No issues found
flutter test         # expect: all 20 tests pass
```

## Build and install on an Android phone

```bash
flutter build apk --release --target-platform android-arm64
adb devices                                   # confirm exactly which device you are targeting
adb install -r -d build/app/outputs/flutter-apk/app-release.apk
```

- `-r -d` replaces the app and **keeps the user's data**. Never use `flutter install`, `adb uninstall`, or clear
  storage on a phone with real data.
- Do not launch the app (`adb shell monkey ...`) unless the owner asks.
- Compare `adb shell dumpsys package app.breathagain.breath_again | grep lastUpdateTime` with the newest source
  file time to see whether a reinstall is needed.
- Confirm no network permission after dependency changes:
  `aapt dump permissions build/app/outputs/flutter-apk/app-release.apk` must not list `INTERNET`.
- The simulator/emulator: shut down anything you started when you finish.

## Voice model

`assets/voice/` holds `voice.onnx`, `tokens.txt`, `espeak-ng-data.zip` (Piper `hfc_female`, medium). On first use
the app unpacks the espeak data and creates cached clips under its private support directory. To change voice
behaviour, edit `neural_speech_engine.dart` / `phrasing.dart` and **bump the clip version string**.

## Publish to GitHub

Remote: `https://github.com/siddheshpawarcodes/Breathe-again` (public), branch `main`.

1. Make sure the working copy excludes `build/`, `.dart_tool/`, `.idea/`, `*.iml`, `local.properties`,
   `.flutter-plugins-dependencies`, `.DS_Store`.
2. Commit with a clear message.
3. Push. **Never paste a token into chat or a command line that is logged.** The owner's pattern is to run this
   in their own terminal and type the username and a fine-grained token at the prompt:

   ```bash
   git -c credential.helper= push origin main
   ```

   `credential.helper=` disables credential caching so the token is not stored. Afterwards the owner can delete the
   token on GitHub if it is no longer needed.
4. The repo is public and contains the owner's affirmations. Do not add diaries, exports, backups, keys or
   screenshots of real user data.

## Troubleshooting

| Symptom | Likely cause / fix |
| --- | --- |
| Gradle error mentioning AGP or compileSdk after upgrading packages | A plugin moved past this project's AGP; keep the pins in DECISIONS.md |
| Neural voice silent or empty clips | `sherpa_onnx` was bumped beyond 1.13.8; revert the pin, delete the clip cache |
| Old voice still heard after a code change | Clip cache version not bumped |
| Push says 403 | The signed-in GitHub account lacks write access; use the owner's own token in their terminal |
| Black phone screenshot | The screen is asleep, not a crash; check `dumpsys power` and logcat for FATAL |
| Reminders not firing | Notification permission denied, battery optimisation, or fewer than 5 logged events for risk reminders |
