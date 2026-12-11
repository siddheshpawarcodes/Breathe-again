# Architecture

Flutter 3.44 / Dart 3.12, Android and iOS. Single-package app, no backend.

## Layers

```
UI (screens, widgets)  ──reads/writes──▶  AppState (ChangeNotifier, provider)  ──▶  breath_again_data.json
        │                                         ▲
        │ plays                                   │ onRiskDataChanged
        ▼                                         │
SessionController ──▶ SpeechEngine (Piper | system TTS)      Notifier ◀── RiskInsights (risk.dart)
        └──────────▶ AmbientSynth (generated WAV loops)
```

## Data (`lib/data/`)

- `models.dart`: `Profile` (quit date, cigarettes/day, price, reasons, triggers, `plans`, supporter, quitline),
  `Craving`, `Slip`, `CheckIn`, `JournalEntry`, `SessionLog`, `AppSettings` (voice, pace, volumes, reminders,
  `riskReminders`, PIN hash, discreet notifications). Every `fromJson` tolerates missing keys.
- `app_state.dart`: the only mutable store. Loads on start, saves after each change with an atomic write
  (temp file + rename) and keeps a `.bak`. `onRiskDataChanged` fires after `logCraving`, `logSlip`,
  `updateProfile` so reminders are re-planned.
- `risk.dart`: `RiskInsights.riskHours` (needs at least 5 events; weights by craving intensity and slips, spreads
  to neighbouring hours at 0.4, returns up to 3 hours at least 3 h apart) and `topTriggerNear`.

## Content (`lib/content/content.dart`)

Parses `content/affirmations.md` (bundled asset) into affirmations and the long script, defines the seven audio
`SessionDef`s, and holds `kTriggerIdeas`, `kGenericIdeas`, `kDistractions`, `kQuitlines`.

## Audio (`lib/audio/`)

| File | Role |
| --- | --- |
| `speech_engine.dart` | `SpeechEngine` interface; `SystemSpeechEngine` (flutter_tts, phrase by phrase); `SpeechEngines.create()` returns `NeuralSpeechEngine(fallback: SystemSpeechEngine())` |
| `neural_speech_engine.dart` | Piper `hfc_female` (en_US, medium, 22.05 kHz) through `sherpa_onnx` in a persistent worker isolate; per-phrase WAV clips cached in `<appSupport>/voice/clips` keyed by sha256 of `v4|speed|text` |
| `phrasing.dart` | `Phrasing.split` cuts text at sentence/clause marks and sizes the pause after each phrase; deterministic jitter so repeats do not sound robotic |
| `ambient_synth.dart` | Generates seamless looping WAVs (Calm Pad, Ocean Waves, Soft Rain, Gentle Wind, Deep Drift) on first use; nothing ships as audio |
| `session_controller.dart` | Timeline player: mixes ambient and voice, per-line `voiceRate`, volumes, sleep timer, `setPace`, `saveVolumes` |

### Voice pipeline (neural)

1. Text cleaned by `_spoken()` (dots/dashes become commas so the model breathes naturally).
2. `Phrasing.split` produces phrases with pause lengths: ellipsis 1100 ms, question 800, full stop 750,
   colon 450, comma 300. Pace factors per phrase type; ±3 % pace and ±12 % pause jitter seeded by the text.
3. Piper synthesises each phrase (`speedFor(rate) = (0.50 + rate*0.95).clamp(0.62, 1.18)`; noise 0.667/0.8).
4. `_writeSoftWav` finishes the clip: light low-pass, small Schroeder room reverb (4 combs + 2 all-pass, 0.30 s
   tail), peak-normalise to 0.80, 0.06 s lead-in, fades 0.04 s in / 0.20 s out. The pause after a phrase is
   shortened by 220 ms (min 120 ms) because the clip already carries its own tail.
5. Clips are cached; the first play of a new line costs synthesis time, later plays are instant.

On Android the default voice is the phone's `-x-tpc-` (Google) voice if one exists (`_preferTpcVoice` in
`main.dart`); the neural voice is selectable in Settings → Voice and is badged "CALM".

## UI (`lib/screens/`, `lib/widgets/`)

- `shell.dart`: bottom nav (Home, Train, Track, Journal, Settings). The bar sits **below** the content (not
  `extendBody`) so it never overlaps lists.
- Settings is a tile hub (10 tiles) with sub-pages under `screens/settings/`; shared building blocks are in
  `settings_kit.dart`.
- `player_screen.dart`: full-screen scenes with slow Ken-Burns crossfades, motes, breathing guide, play/pause
  docked above the controls card, Sound sheet (volumes, pace stepper).
- `rescue_screen.dart`: 10-minute craving delay with breathing ring, reasons, trigger plan, distraction idea,
  call/message a supporter, voice session, "log it" and "I smoked anyway".
- `onboarding_screen.dart`: its top overlay fades with the page position so it never covers the welcome page.
- `scenery.dart`: painted misty-hills background behind every screen (no image files).
- `lock_screen.dart` + `_Root` in `main.dart`: PIN lock, and the contents are hidden in the app switcher.

## Services (`lib/services/`)

- `notifier.dart`: `sync()` = cancel all, then daily reminder if on, then risk-hour reminders if on (ids 2000+,
  channel `risk_time`, next 14 days, 10 minutes before each hard hour). Bodies are neutral unless discreet mode
  is off.
- `contact.dart`: `tel:` and `sms:` launches only.
- `quick_launch.dart`: Android long-press shortcut "Craving rescue" → `rescueRequested` notifier → Shell.

## Platform config

- Android: `app.breathagain.breath_again`; manifest has POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED,
  ACCESS_NETWORK_STATE, VIBRATE and `<queries>` for tel/sms. **No INTERNET.** `allowBackup=false`.
- iOS: bundle `app.breathagain.breathAgain`; `LSApplicationQueriesSchemes` tel, sms. iOS has not been built or
  run on a device in this project's history (see ROADMAP).

## Assets

- `assets/voice/`: `voice.onnx` (about 60 MB), `tokens.txt`, `espeak-ng-data.zip`, `MODEL_CARD.txt`. Licence is
  CC BY-NC-SA 4.0 (non-commercial); fine for personal use, **not for a commercial release**.
- `assets/scenes/`: eight 1290x2796 generated scenes (`tools/generate_scenes.py`).
- `assets/icon/icon.png`, `assets/images/hero.jpg`: the owner's artwork (figure walking from dark clouds into light).
