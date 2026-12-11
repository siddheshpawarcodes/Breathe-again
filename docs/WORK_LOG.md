# Work log

Chronological record of what was built, fixed and checked. **Append a new entry at the bottom for every
meaningful change** (date, what, why, how it was verified, what was NOT verified). Keep it factual.

Verified = run and observed. Not verified = written but not exercised on a device.

---

## 2026-12-11 — Initial build to effectiveness release (one long session)

Owner brief: a Flutter app for personal use to quit smoking. Fully local and offline, no backend, affirmations and
subconscious-mind training, text converted to audio over soothing sound, attachable local text-to-audio engine,
glassmorphism, palette 0D2B52 / 1B3644 / 6EA900 / A10B2B, owner's image as app icon, full-screen calming visuals
that change like video during audio, tracker and journal. Owner is not available for decisions: pick the
recommended option.

### 1. Foundation
- Affirmations (35) and the long "Smoking Deceptions" script stored in `content/affirmations.md`, bundled as an asset.
- App shell with Home, Train, Track, Journal, Settings; onboarding; PIN lock; `AppState` + JSON persistence.
- Seven audio sessions, generated ambient loops, player with crossfading scenes, breathing guide, sleep timer.
- Eight generated scenes in `assets/scenes/`; owner's image used for the launcher icon (`flutter_launcher_icons`).
- No `INTERNET` permission. Verified with the permission dump of the release APK.

### 2. Soft look
- Painted faded scenery behind every screen (`widgets/scenery.dart`).

### 3. Calm, female, human voice
- Replaced the machine-like system voice with on-device Piper `hfc_female` via `sherpa_onnx` (see DECISIONS for the
  pin to 1.13.8 and the empty-audio problem with 2.x). System voice stays as the fallback.
- Phrase-level reading with pauses, pace variation, then a small room reverb and low-pass finish. Clip cache `v4`.
- Owner feedback: "Much better".
- Android default voice is the Google `-x-tpc-` voice when present (owner request); neural voice still selectable.

### 4. Settings redesign
- Tile hub with sub-pages (Profile, Voice, Sound, Reminders, Privacy, Data, About, later My plan and Support).
- Voice page lets the user hear each voice, adjust pace (−/+ stepper), and background volume.

### 5. Layout fixes
- Bottom bar no longer overlaps lists (nav sits below content).
- Player: play/pause docked above the controls.
- Onboarding: top overlay fades by page position (fixed overlap on the welcome page).

### 6. Effectiveness release (the "top five")
- Per-trigger if-then plans (`Profile.plans`, `plan_sheet.dart`, `settings/plan_page.dart`).
- Craving rescue screen with 10-minute delay (`rescue_screen.dart`), Android long-press shortcut.
- On-device risk-hour learning (`data/risk.dart`) and "before a hard hour" reminders (`services/notifier.dart`).
- Slip flow leads into writing a stronger plan.
- Support page: quit-aid information, supporter call/message, quitlines, own helpline.

### 7. Publishing
- Pushed to the public GitHub repo `siddheshpawarcodes/Breathe-again` (two pushes). Authentication was done by the
  owner typing a fine-grained token into their own terminal; the token was never shared in chat or stored.
- Added these agent docs (`CLAUDE.md`, `AGENTS.md`, `docs/`).

### Verification status at end of session
- `flutter analyze`: no issues. `flutter test`: 20 tests pass (parser, stats, PIN, phrasing, risk hours, profile
  JSON round trip including old backups).
- Release APK (arm64, ~168 MB) installed on an Android phone with `adb install -r -d` (data preserved).
  Observed on device by screenshot: Home with new SOS text and plan card, rescue screen (countdown, breathing ring,
  cards), Settings hub with My plan and Support tiles, My quit plan page, Support page, the "Craving rescue"
  dynamic shortcut registered.
- **Not verified on a device:** how the voice actually sounds after the last tuning beyond the owner's "Much better",
  risk-hour reminders actually arriving, tapping Call/Message, the long-press shortcut, saving a plan end to end,
  the onboarding overlay fix live (the phone already had a profile), notification permission flow, PIN flow,
  audio with the screen locked, anything on iOS.

### Problems met and how they were solved
| Problem | Fix |
| --- | --- |
| Android build failed with notifications plugin 23.x (needs AGP 9.1+/compileSdk 37) | Pinned `^22.3.1` |
| Voice model download was slow on one connection | Parallel range requests |
| Neural voice returned empty audio with `sherpa_onnx` 2.x | Pinned 1.13.8 |
| Voice preview raced when tapping quickly | Token counter cancels stale previews |
| Welcome screen overlay overlapped title | Position-driven opacity |
| `use_build_context_synchronously` lints | `context.mounted` checks |
| First `git push` returned 403 (this machine was signed into a different GitHub account) | Owner pushed with a fine-grained token in their own terminal using `git -c credential.helper= push origin main` |
| Phone screenshot was black | Screen was asleep (dozing), app was alive |

---

<!-- Add the next entry below: "## YYYY-MM-DD — short title", then what / why / verified / not verified. -->
