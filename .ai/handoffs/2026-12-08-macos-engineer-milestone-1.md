# Handoff: milestone 1, Finder to Batch Rename

- Date: 2026-12-08
- From: macos-engineer (with security-reviewer review)   To: tech-lead, then owner
- Milestone / task: m1 vertical slice: FinderSync menu -> mailbox `rename` -> app opens Batch Rename -> history + undo
- Status: done except the real Finder click (not verified). Committed locally in 5 commits, not pushed.

## Goal
Prove the extension-to-app slice end to end with one real action, safely.

## Done (with evidence)
- Contract written first in `docs/api-spec.md` section 1 (actions, validation, limits) -- reviewed.
- `Core/MailboxValidator.swift`: known actions only; absolute paths, 1024 UTF-8 bytes, no NUL, must exist, max 1000, dedupe, `..` resolved, request age window (10 min past, 60 s future) -- verified by `swift test`.
- `Mailbox.drain/post` hardened after the security review: regular files only (no symlink/FIFO), 2,000,000 byte cap, 50 files per drain, safe ids only -- verified by tests that failed first (6 red) and pass now.
- `FinderSync` menu item "Đổi tên hàng loạt…" posts `rename` with the selection; spike item removed -- builds and the extension loads (no real click).
- App side: `AppState+Mailbox.swift` validates, loads items into Batch Rename, never renames without Apply, keeps the previous undo -- verified end to end by simulating extension requests against the real App Group with real files and reading `/usr/bin/log`: good request accepted (items=3); unknown action, relative path, missing file, stale and future-dated requests rejected with correct reasons; symlink and oversized files dropped; mailbox emptied; no file touched; no paths in logs.
- `BatchRename` rolls the whole batch back when a source is missing mid-batch (new test; it already passed) -- verified.
- `make check`: secret scan passed, 29 tests, 0 failures. `make build`: BUILD SUCCEEDED.
- `AppState.swift` is 354 lines (was 362): mailbox code moved to `AppState+Mailbox.swift` (47 lines).
- Security review (agent): pass, 5 should-fix items; all 5 fixed (drain limits, future timestamps, byte length, undo preserved, id validation). Not re-reviewed after the fixes.

## Not done / unknown
- NOT verified: a real right-click or toolbar click in Finder produces the request. Owner must click once ("Đổi tên hàng loạt…") and see the app switch to Batch Rename with the files. Until then only the app side is proven.
- NOT verified: Quick Look rendering of `.md` (carried over from m0).
- NOT built: persisted history and undo screen (S27). Undo works for the last batch in the running app only; the history table is written but nothing reads it back.
- NOT built: if the main window is closed, a request sets state but does not reopen the window.
- Security note, accepted: the mailbox folder is not authenticated; any process of the same user can write to it. Protection = validation, limits, and the Apply step.
- CI: the first GitHub Actions run (commit 97375a0) was cancelled in 1 second with "The configuration 'macos-14-arm64-us-xl' is not supported". The workflow never ran; cause not confirmed. Owner decision: CI is paused (manual dispatch only).
- Correction to the m0 handoff: the m0 "no errors in log" check used `log show`, which in zsh is a shell builtin and failed silently. Repeated here with `/usr/bin/log`: the extension logs show only normal start and stop, no errors. Crash-report folder was and is empty. Use `/usr/bin/log` in all future checks.

## Commits (one per function)
- `adae43b` feat(core): validate mailbox requests from extensions
- `6023a3c` fix(core): harden mailbox drain and post against untrusted input
- `fb057e5` test(fileops): a missing source rolls the whole rename batch back
- `a277cea` feat(app): open Batch Rename from the Finder menu
- `fc1b5bb` docs: document the rename mailbox contract and update feature progress
- `d8b1c97` chore: pause CI and keep third-party skills local
- Then one docs commit: status, decisions, this handoff.
- Note: the pre-commit hook blocked the first attempt: a test variable named `secretish` matched the "hard-coded credential" rule (false positive). Renamed to `samplePath`; the rule was not weakened.

## Decisions made by the owner after this work (recorded in `.ai/decisions.md`)
Commit per function; CI paused (manual dispatch only); skills not published; repo stays private until the app is finished.

## Decisions still waiting for the owner
1. Push the local commits to `origin` (not asked yet).
2. PRD items marked OWNER; Quick Share model at milestone 6.

## Files touched
- New: `Packages/LHFinderKit/Sources/Core/MailboxValidator.swift`, `Tests/CoreTests/MailboxValidatorTests.swift`, `Tests/CoreTests/MailboxHardeningTests.swift`, `App/AppState+Mailbox.swift`, this handoff.
- Modified: `Mailbox.swift`, `Extensions/FinderSyncExt/FinderSync.swift`, `App/AppState.swift`, `Tests/FileOpsTests/BatchRenameTests.swift`, `docs/api-spec.md`, `replica/features.csv` (progress row only), `.ai/handoffs/README.md`.
- No protected file edited (no entitlements, project.yml, schema, gitignore).

## Risks and surprises
- Tests that do not discriminate are worthless: the first oversized-file test passed on the old code because the file was invalid JSON. Fixed by using valid JSON plus padding. Watch for this when adding security tests.
- `log` in zsh is a builtin; use `/usr/bin/log`.

## Next steps (in order)
1. Owner: click in Finder, report. Also Quick Look check.
2. tech-lead: accept m1 or request changes; qa-engineer re-run `make check` and `make build` on a clean checkout.
3. security-reviewer: quick re-review of the fixes (drain, validator, id check).
4. Plan milestone 2: Drop Tray (S06), Copy To/Move To (S08), Quick Look extensions (S11), Find files (S10). First extract image/PDF/search logic out of `AppState.swift` into modules.

## How to resume
- Read: `.ai/rules.md`, `.ai/architecture.md`, `docs/api-spec.md` section 1, this file.
- Run: `make check`, `make build`; for the manual check, `open build/Build/Products/Debug/LHFinder.app`, then right-click files in Finder.
- Start with: ask the owner for the result of the Finder click.

## Sign-off
- qa-engineer: pass for what is automated (29 tests, build); Finder click pending
- security-reviewer: pass with 5 should-fix items, all fixed; re-review pending
- tech-lead: pending
