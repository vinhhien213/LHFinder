# Project status (update at the end of every work chunk)

Last updated: 2026-12-08, after milestone 1. Read this first in a new session, then `.ai/decisions.md`, then the newest handoff.

## Where we are
- Milestone 0 (foundation, signing spike): done and pushed.
- Milestone 1 (Finder to Batch Rename): built, tested, security-reviewed, committed locally, **not pushed**. Real Finder click **not verified**.
- Next: milestone 2 (Drop Tray, Copy/Move To, Quick Look extensions, Preview, Find files). Before it, extract image/PDF/search/OCR logic out of `App/AppState.swift` into modules (that file is 354 lines, limit 300; `App/ContentView.swift` is 446).

## What works (verified)
- Signed Debug build with the free Apple Development identity; App Group works without an embedded profile.
- `make check`: secret scan passes; 29 package tests pass. `make build` succeeds.
- Mailbox path from the app side, end to end with real files: valid `rename` request accepted; unknown action, relative path, missing file, stale and future-dated requests rejected; symlinks and oversized files dropped.

## Not verified / not built
- A real right-click or toolbar click in Finder producing the request (owner must click once).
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
