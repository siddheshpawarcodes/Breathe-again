# AGENTS.md

Instructions for AI coding agents working in this repository.

**Start with [`CLAUDE.md`](CLAUDE.md).** It holds the project's rules, commands, code map and workflow, and it
applies to every agent, not just Claude.

Then, as needed:

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md): how the app, audio pipeline and data layer fit together
- [`docs/DECISIONS.md`](docs/DECISIONS.md): why things are the way they are (read before changing a pinned version or the voice)
- [`docs/WORK_LOG.md`](docs/WORK_LOG.md): chronological log of what was built, fixed and verified
- [`docs/ROADMAP.md`](docs/ROADMAP.md): next ideas and unverified areas
- [`docs/RUNBOOK.md`](docs/RUNBOOK.md): build, install, test on device, and publish steps

Short version of the rules: the app is offline and private (no `INTERNET` permission, no network calls, no
analytics), the owner's affirmation text is not to be rewritten, never put made-up personal data into a real
user's app, and keep a log entry in `docs/WORK_LOG.md` for each meaningful change.
