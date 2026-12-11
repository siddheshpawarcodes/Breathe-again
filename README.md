# Breath Again

> **Working on this with an AI agent or as a new contributor?** Start with [`CLAUDE.md`](CLAUDE.md)
> (rules, commands, code map), then [`docs/`](docs/) for architecture, decisions, the work log and the roadmap.

A private, fully offline quit-smoking companion. Affirmations and "subconscious training" audio sessions play over
calm, slowly changing full-screen visuals, with a craving-rescue mode, tracker and journal.

* **No backend. No accounts. No analytics. No network.** The release Android build declares no `INTERNET`
  permission, and Android cloud backup is disabled. All data lives in one JSON file in the app's private sandbox.
* **Your words** live in [`content/affirmations.md`](content/affirmations.md) and are bundled into the app.
  Edit that file and rebuild to change what the app says. Nothing else needs touching.

## Run it

```bash
flutter pub get
flutter run                      # any connected phone / simulator
flutter build apk --release      # Android
flutter build ios --release      # iOS (needs signing in Xcode)
flutter test                     # parser + stats + PIN tests
```

## What is in the app

| Tab | What it does |
| --- | --- |
| **Home** | Live smoke-free clock, big red **craving SOS**, cigarettes not smoked, money saved, life regained, daily check-in + mood, affirmation of the day (tap to hear it), next health milestone, your own reasons |
| **Train** | 7 audio sessions: Craving Rescue, Core Reprogramming (all affirmations), Smoking Deceptions (long script x3), Morning Intention, Sleep Programming (30 min, fades out), My Words, Silent Focus |
| **Track** | Calendar, streaks, craving chart, risky hours, top triggers, savings projection, health timeline, history. Log cravings, log a slip without shame (best streak is always kept) |
| **Journal** | Private journal with mood, tags, search, prompts |
| **Settings** | Profile, voice speed/pitch/voice choice, default sound, visuals, daily reminder, PIN lock, backup/restore, erase everything |

### The player
Full-screen, high-resolution scenes crossfade slowly while drifting and zooming (so stills feel like calm video), with
drifting light motes, an optional breathing guide (in 4s / out 6s), the spoken line shown softly on screen, a sleep
timer, a screen-dim mode, and live control of voice / sound volume. Tap the screen to show or hide controls.

## How the "local text-to-audio engine" works

```
text (content/affirmations.md)
   -> SessionDef timeline            lib/content/content.dart
   -> SpeechEngine.speak()           lib/audio/speech_engine.dart     on-device voice (Siri / Android TTS)
   +  AmbientSynth (WAV loops)       lib/audio/ambient_synth.dart     synthesised on first use, cached
   -> mixed live by                  lib/audio/session_controller.dart
```

* Background sounds (Calm Pad, Ocean Waves, Soft Rain, Gentle Wind, Deep Drift) are **generated mathematically on the
  phone** the first time they are needed and cached as seamless-loop WAV files. No audio files ship in the app and
  nothing is downloaded.
* Speech uses the phone's own offline voices. For a more natural voice, install an *Enhanced / Premium* voice in the
  phone's accessibility (iOS) or text-to-speech (Android) settings, then pick it under Settings -> Voice & sound.
* **Attaching another local engine** (for example a bundled Piper or Sherpa-ONNX neural voice): implement the
  `SpeechEngine` interface and return it from `SpeechEngines.create()`. Nothing else in the app changes.

## Visuals

The eight scenes in `assets/scenes/` (1290x2796) are procedurally generated original artwork in the same palette as the
app icon. Regenerate or add more with:

```bash
python3 -m venv .venv && .venv/bin/pip install numpy pillow
.venv/bin/python tools/generate_scenes.py
```

To use your own photographs instead, drop high-resolution JPEGs into `assets/scenes/` and add them to `kScenes` in
`lib/widgets/visuals.dart`.

## Privacy & security notes

* PIN lock (4-8 digits) is stored only as a salted, iterated SHA-256 hash. The app-switcher preview is hidden while
  locked. There is deliberately no recovery: "Forgot PIN" erases the app's data.
* Reminders are scheduled by the phone's own notification system; the default wording is neutral so nothing
  sensitive shows on the lock screen.
* Backups are manual: *Copy a backup* puts JSON on the clipboard (the PIN is excluded). Paste it somewhere safe.
* iOS note: files in the app sandbox are included in the user's own encrypted iCloud/iTunes device backup. Turn that
  off for the app in iOS Settings -> Apple ID -> iCloud -> Manage Storage -> Backups if you want zero copies.

## Known limits

* Android: audio sessions pause if the OS kills the app in the background. iOS keeps playing with the screen locked.
* The health timeline and "life regained" (about 11 minutes per cigarette) are general public-health estimates,
  not medical advice.

## Soft scenery background

`lib/widgets/scenery.dart` paints a faded landscape (moon glow, faint stars,
layered misty hills, quiet pines, slowly drifting mist) behind every screen.
It is drawn in code, so it needs no image files and works offline. To make it
fainter or stronger, change `_k` in `_ScenePainter`.

## Android build note

`flutter_local_notifications` is pinned to the 22.x line (`^22.3.1`). Version
23 needs a newer Android Gradle plugin and compileSdk 37 than this project
uses. Release APK: `flutter build apk --release` (no INTERNET permission).

## Built to actually help you quit

- **My quit plan** (Settings → My plan): pick what you will do instead for each trigger.
  Plans show up in the craving rescue and in reminders.
- **Craving rescue** (Home → "I'm having a craving", or long-press the app icon on Android):
  a 10-minute delay with a breathing guide, your reasons, your plan, a "do this now" idea,
  one-tap call or message to a person you choose, and the calming voice session.
- **Before a hard hour**: the app learns, on the device only, when your cravings and slips
  cluster and nudges you 10 minutes before (Settings → Reminders).
- **Slips become plans**: after logging a slip, the app helps you write a stronger plan for that trigger.
- **Support**: honest information on quit aids (nicotine replacement, varenicline, cytisine,
  bupropion), national quitlines, your own helpline and a supporter. The app never sends anything:
  calls and texts are made by you in the phone's own apps.
