# Decisions and why

Newest at the bottom of each group. Add a row when you make a non-obvious choice.

## Product and privacy

| Decision | Why |
| --- | --- |
| Fully offline, no `INTERNET` permission | Owner's explicit requirement: no data leaks, no backend. Enforced by omission, so it cannot silently regress |
| One JSON file with atomic write + `.bak` | Simple, inspectable, survives a crash mid-write; no database needed for this volume |
| `allowBackup=false`; manual clipboard backup | Avoids cloud copies of very personal data; PIN excluded from backups |
| PIN stored as salted, iterated SHA-256; no recovery ("Forgot PIN" erases data) | A recovery path would be a leak path |
| Discreet notification wording by default | Lock-screen text must not reveal what the app is |
| Calls and texts via `tel:`/`sms:` launch, never sent by the app | The app stays network-free and the user stays in control |
| Quit-aid info is general and defers to a doctor/pharmacist | App is not a medical device; keeps claims honest |
| Quitline numbers shown with "double-check" note | Numbers change; wrong help numbers are harmful |
| Risk-hour learning is on-device, needs 5+ events | Few events give noise; nothing is uploaded |
| Risk reminders default **off**, ask notification permission on enable | Avoid surprising the user |

## Audio

| Decision | Why |
| --- | --- |
| On-device Piper `hfc_female` through sherpa-onnx, system TTS as fallback | Owner wanted a softer, calmer female voice, not machine-like, and an attachable local engine. Fallback keeps sessions working if the model fails |
| `sherpa_onnx` pinned to exactly 1.13.8 | 2.x removed built-in espeak phonemization and returned empty WAVs for this model |
| Phrase-by-phrase reading with pauses and jitter | Owner asked for "human" and "soulful". Whole-paragraph synthesis sounded flat; pauses and slight pace variation fixed it (owner confirmed "Much better") |
| Light room reverb and low-pass on each clip | Removes the dry, close-mic "machine" edge. Parameters in ARCHITECTURE.md |
| Clip cache key includes a version (`v4`) | Any change to the voice pipeline must invalidate old clips; bump the version |
| Persistent worker isolate for synthesis | Keeps the UI at 60 fps; model load is expensive |
| Android default voice = Google `-x-tpc-` voice when present | Owner asked for "TPC". The neural voice remains selectable |
| Background loops generated mathematically on first use | No audio assets, no licensing, small download of loops |
| Voice pace is a −/+ stepper (0.20–0.60), default 0.40 | Owner asked to manage pace; steppers are easier than sliders for a calm UI |

## Build and platform

| Decision | Why |
| --- | --- |
| `flutter_local_notifications ^22.3.1` | 23.x needs AGP 9.1+/compileSdk 37 which this project does not use |
| Release APK built arm64-only (~168 MB) | The 60 MB model plus native ONNX runtime is large; arm64 covers modern phones |
| Update with `adb install -r -d`, not `flutter install` | `flutter install` uninstalls first and wipes the user's data |
| Voice model committed to git (60 MB) | App must work offline from the first run; GitHub warns above 50 MB but accepts it. Consider Git LFS if more models are added |
| Repo is public | Owner chose to push to a public repo. **It includes the owner's affirmations file.** Mention this before adding anything more personal |

## UI

| Decision | Why |
| --- | --- |
| Glassmorphism via `BackdropFilter`, palette 0D2B52 / 1B3644 / 6EA900 / A10B2B | Owner requirement |
| Painted scenery background instead of images | Soft, faded, offline, zero asset weight |
| Settings as tile hub + sub-pages | Owner disliked the flat settings list |
| Bottom nav sits below content (no `extendBody`) | Fixed overlap of bar and content reported by the owner |
| Player play button docked above controls | Owner request: not between controls |
| Onboarding overlay opacity follows page position | A boolean switch flipped mid-animation and overlapped the welcome page |

## Effectiveness features (why these five)

Chosen because craving moments, not general motivation, are where quits fail:
1. **If-then plans per trigger**: implementation intentions are among the best-supported techniques.
2. **Craving rescue with a 10-minute delay**: most cravings pass in minutes.
3. **Learned risk hours + pre-emptive reminder**: helps before the craving, not after.
4. **Slips become plans**: turns a lapse into learning instead of shame.
5. **Support page**: quit aids roughly double success, so the app says so and points to real help.
