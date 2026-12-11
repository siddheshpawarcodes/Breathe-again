# Roadmap and open items

Nothing here is promised. Items marked **ask** need the owner's go-ahead before building (they change what the
app does or stores).

## Unverified on a real device (check these first)

- Risk-hour reminders actually fire at the right time (needs 5+ logged cravings/slips and the toggle on).
- Call and Message buttons (rescue screen and Support page) open the phone's dialer / messages app.
- Android long-press "Craving rescue" shortcut opens the rescue screen from a cold start and from background.
- Saving a plan end to end, and the slip → "make a stronger plan" flow.
- Onboarding welcome page overlay fix, on a fresh install (use a throwaway profile or emulator).
- Notification permission flow (Android 13+), PIN set/lock/forgot flow, app-switcher hiding.
- Audio with the screen locked (Android may pause if the OS kills the app).
- Everything on iOS: it has never been built or run here. Needs Xcode signing, then check sherpa_onnx, the
  quick action, `tel:`/`sms:` queries, and notifications.

## Ideas from the effectiveness review (ask)

1. **Safe backup file**: export/import an encrypted file instead of clipboard JSON.
2. **Withdrawal tracker**: log symptoms (sleep, irritability, focus) and show they ease over weeks.
3. **Heavier week 1–2 support**: more prompts and rescue nudges early, when relapse risk is highest.
4. **Weekly summary**: a short, kind, on-device recap (cravings resisted, hardest hour, plan used).
5. **Check-in nudges after a slip**: gentle next-day message.
6. **Smaller APK**: split models per ABI, or download-free but compressed voice (currently ~168 MB arm64).

## Technical debt and watch-outs

- `sherpa_onnx` and `flutter_local_notifications` are pinned; revisit when AGP/compileSdk is upgraded (see DECISIONS).
- The voice model is CC BY-NC-SA 4.0: do not publish commercially without replacing it with a permissively
  licensed voice.
- `assets/voice/voice.onnx` (60 MB) is in git; move to Git LFS if more models are added.
- Quitline numbers and quit-aid wording need periodic review and a "double-check" note stays on screen.
- No integration or widget tests yet; logic tests only. A smoke test that boots the app on an empty profile would
  be a cheap addition.
