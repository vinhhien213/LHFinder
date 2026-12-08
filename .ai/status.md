# Project status (update at the end of every work chunk)

Last updated: 2026-12-08, after waves 1 to 3 (see `.ai/handoffs/2026-12-08-macos-engineer-waves-1-3.md`). Read this first in a new session, then `.ai/decisions.md`, then the newest handoff.

## Where we are
- Milestone 0 (foundation, signing spike): done and pushed.
- Milestone 1 (Finder to Batch Rename): done; the owner verified a real Finder click. Committed locally, **not pushed**.
- Module extraction (image, PDF, search, OCR out of `AppState`; `ContentView` split): done. See `.ai/handoffs/2026-12-08-macos-engineer-module-extraction.md`.
- Milestone 2 started: Copy To / Move To (S08) built and tested, UI and Finder menu not clicked through; security review done and its fixes applied (open notes in the handoff). See `.ai/handoffs/2026-12-08-macos-engineer-copy-move-to.md`. Behavior fixes (`đ` folding, `-lhfinder` suffix) done.
- Waves 1 to 3 of `.ai/backlog.md` are code done with tests; the owner has not clicked through the new screens. Blockers are listed once in the backlog.
- Next in milestone 2 (originally listed as): behavior fixes listed in that handoff, then milestone 2 (Copy/Move To, Drop Tray, Find files hotkey, Quick Look + Preview, image/PDF basics). Later milestones: `replica/architecture.md` "Build order".

## What works (verified)
- Signed Debug build with the free Apple Development identity; App Group works without an embedded profile.
- `make check`: secret scan passes; 334 package tests pass (plus 8 Worker tests, npm test in worker/). `make build` succeeds.
- Mailbox path from the app side, end to end with real files: valid `rename` request accepted; unknown action, relative path, missing file, stale and future-dated requests rejected; symlinks and oversized files dropped.

## Not verified / not built
- Screens (merge PDF, search, OCR, image export) clicked through in the running app after the refactor.
- Quick Look preview of `.md` files.
- Persisted history and undo screen (S27): undo only covers the last batch while the app runs.
- GitHub Actions: re-enabled (runner label `macos-15` is an untested guess); has never run successfully.
- Everything from milestone 2 on.

## Repo state
- Branch `main`; remote `origin` = `vinhhien213/LHFinder` (private). Pushed up to `97375a0`; later commits are local only.
- `git log --oneline` shows one commit per function.

## How to work
- `make setup` once, then `make check` and `make build`. Use `/usr/bin/log`, not `log` (zsh builtin).
- Roles and workflow: `.ai/team.md`. Rules and protected files: `.ai/rules.md`. Architecture: `.ai/architecture.md`.

## Open questions for the owner
- Quick Share model (self-hosted proposed), at milestone 6.
- PRD items marked OWNER in `docs/prd.md`: primary user, success measures, Intel support.
