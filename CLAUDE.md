# CLAUDE.md — Breath Again (read this first)

This file is the quick-start for any AI coding agent (Claude Code, Codex, Cursor, Copilot, etc.) or new human
contributor. `AGENTS.md` points here. Deeper material is in [`docs/`](docs/).

## What this is

**Breath Again** is a private, fully offline Flutter app (Android + iOS) that helps one person quit smoking:
spoken affirmations and "subconscious training" sessions over a soft background sound and slowly changing
full-screen visuals, plus a craving rescue, tracker, journal, trigger plans and quit-support info.
It was built for the owner's personal use. The owner is not available for day-to-day decisions: **choose the
best-recommended option and record it in [`docs/DECISIONS.md`](docs/DECISIONS.md).**

## Non-negotiable rules

1. **Offline and private.** No backend, accounts, analytics, crash reporting or network calls. The Android
   manifest must never declare `INTERNET`. Do not add a package that needs the network at runtime. Check with
   `aapt dump permissions` on a release build after any dependency change.
2. **No data leaves the device.** Calls/SMS are handed to the phone's own apps via `url_launcher`; the app sends
   nothing itself. Backup is manual (clipboard JSON). `allowBackup=false` on Android.
3. **The user's words are sacred.** `content/affirmations.md` holds the owner's 35 affirmations and the long
   "Smoking Deceptions" script. Do not rewrite or "improve" them. Edit only when asked.
4. **Visual identity.** Glassmorphism everywhere, palette `0D2B52` `1B3644` `6EA900` `A10B2B`, calm and soft.
   Use the widgets in `lib/widgets/glass.dart` and the theme in `lib/theme/app_theme.dart`; do not hard-code
   new colour systems.
5. **Never fabricate personal data.** Do not complete onboarding, or log made-up cravings, slips or journal
   entries, on a real user's phone. Use unit tests or a throwaway emulator profile.
6. **Do not launch or reinstall the app on someone's phone unless asked.** Install with
   `adb install -r -d ...` (keeps data). `flutter install` / uninstalling wipes the user's data.
7. **Health claims stay modest.** Quit-aid text says what is generally known and tells the user to ask a doctor
   or pharmacist. The app cannot prescribe. Quitline numbers must be shown with a "double-check" note.

## Commands

```bash
flutter pub get
flutter analyze                  # must print: No issues found
flutter test                     # 20 tests, all must pass
flutter run                      # debug on a connected device
flutter build apk --release --target-platform android-arm64   # ~168 MB (voice model bundled)
adb install -r -d build/app/outputs/flutter-apk/app-release.apk   # update, keeps user data
```

Pinned on purpose (do not bump without reading [`docs/DECISIONS.md`](docs/DECISIONS.md)):
- `sherpa_onnx: 1.13.8` (2.x removed built-in espeak phonemization, producing empty audio).
- `flutter_local_notifications: ^22.3.1` (23.x needs AGP 9.1+/compileSdk 37).

## Map of the code

| Area | Files | Notes |
| --- | --- | --- |
| Entry | `lib/main.dart` | Providers, engine creation, quiet warm-up, `_Root` chooses onboarding/lock/shell |
| State | `lib/data/app_state.dart`, `models.dart` | One `AppState` ChangeNotifier, one JSON file (`breath_again_data.json`, atomic write + `.bak`) |
| Risk learning | `lib/data/risk.dart` | On-device "hard hours" from cravings and slips |
| Content | `lib/content/content.dart` | Parses `content/affirmations.md`; session definitions; trigger ideas; quitlines |
| Audio | `lib/audio/*` | `SpeechEngine` interface, Piper neural engine, phrase splitter, ambient synth, session controller |
| Screens | `lib/screens/*` | Home, Train, Tracker, Journal, Settings hub + `settings/` sub-pages, Player, Rescue, Lock, Onboarding |
| Widgets | `lib/widgets/*` | Glass kit, scenery painter, visuals (scene list), plan sheet, dialogs, pace stepper |
| Services | `lib/services/*` | Notifications (daily + risk-hour), contact (tel/sms), Android quick action |
| Tests | `test/*.dart` | Core (parser, stats, PIN), phrasing, effectiveness (risk hours, profile JSON) |

Details: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## How to work here

- Keep `flutter analyze` clean and `flutter test` green before every commit.
- Persisted models must stay **backward compatible**: new JSON fields need defaults so old backups still load
  (`test/effectiveness_test.dart` covers this).
- If you change the voice pipeline (text cleaning, pauses, reverb, speed), **bump the clip cache version** in
  `neural_speech_engine.dart` (currently `v4`) so stale cached clips are regenerated.
- Heavy audio work (Piper) runs in a worker isolate. Do not call it on the UI isolate.
- After a meaningful change, **append an entry to [`docs/WORK_LOG.md`](docs/WORK_LOG.md)** and, if you made a
  non-obvious choice, add it to [`docs/DECISIONS.md`](docs/DECISIONS.md). Update `README.md` for user-facing
  features. This is how the next agent catches up quickly.
- Commit messages: short imperative subject, a body explaining why. Never commit `local.properties`, `build/`,
  `.idea/`, keys or any user data. Never commit a token.

## Where things stand

See [`docs/WORK_LOG.md`](docs/WORK_LOG.md) (what was done and verified) and
[`docs/ROADMAP.md`](docs/ROADMAP.md) (what is next, and what has NOT been verified on a device).
