# Handoff: Copy To / Move To (milestone 2, screen S08)

- Date: 2026-12-08
- From: macos-engineer (Claude)   To: next macos-engineer / tech-lead
- Milestone / task: m2 first feature, contract agreed by the owner (decision 15)
- Status: partly done (code, tests and security-review fixes done; not clicked through in Finder or in the app window)

## Goal
Send the Finder selection (or files picked in the app) to a favorite or recent folder as a copy or a move: preview, no overwrite, all-or-nothing, undo.

## Done (with evidence)
- Contract: `Packages/LHFinderKit/Sources/FileOps/README.md` (`a395c9f`); mailbox contract in `docs/api-spec.md`.
- `FileOps.FileTransfer` plan/perform/undo (`1ac9542`, 22 tests, including a mutation check: with rollback disabled exactly the 3 rollback tests failed).
- `Core.FolderList` favorites and recents (`921904e`, 11 tests, including a second connection reading what the first wrote).
- Mailbox `copy-to` / `move-to` with optional `destination` (`f6e70a0`, `b4d8930`, 8 tests; destination made optional because "Other..." asks in the app).
- App: Copy / Move To section, confirmation sheet, mailbox handling, history records (`1e9b5b2`). Finder menu with favorites, recents and "Chọn thư mục khác…" (`76cf630`).
- Security review (`security-reviewer`, read-only, did not run code): verdict was blocked on S1/S2, with S3 to S6 advised. Fixed: S3 copy+replace onto itself (`6581385`, test first), S4 rollback failure reported (`22580b6`, test first), S5/S6 read-only open and no disk checks in the extension (`c203438`, tests first), S1 sheet hardening (`app` commit after it; no automated test). S2 (case-variant folders) could not be reproduced: the two regression tests pass on this volume, so no code change.
- Also: search ignores diacritics and folds `đ` (`4e0436a`, 4 tests), exports use `-lhfinder` (`366a2ee`, 1 test).
- Verified by: `make check` -> 103 tests, 0 failures; `make build` -> BUILD SUCCEEDED. End to end with the app running: a `copy-to` request written into the mailbox was drained and logged as accepted (items=2), and the destination folder stayed empty (nothing runs before Apply).
- NOT verified: the confirmation sheet and the new section were not looked at (the app window was behind another app, and the screen was not driven); Apply, the conflict policies, and undo in the real UI; the Finder submenu and a real Finder click; a move across two volumes; the real Trash (tests use a fake).

## Not done / unknown
- Review notes left open on purpose: N1 no deny-list for system folders as Move sources (only the confirmation sheet protects); N3 folder fingerprint is only size and date, so edits inside a folder are not detected before undo; N4 undo is not atomic and `SystemTrash` returns the original URL if the system gives no Trash path; N5 `transferPlan()` runs 3 times per sheet render on the main thread (cache it in the draft); cancel is supported by `FileTransfer` but not wired in the UI, and `Task.detached` does not forward cancellation.
- The Finder menu opens the folder database read-only from the sandboxed extension. Not verified inside the real sandbox (it may fail to read the WAL side files or the path). If so the menu falls back to "Chọn thư mục khác…" only.
- `FolderList` and `OperationHistory` duplicate small SQLite helpers.

## Decisions waiting for the owner
1. Approve `git push` (about 25 local commits; also the first CI run).
2. Click through: in Finder, right-click files -> Copy To -> Chọn thư mục khác…; confirm the sheet appears, press Apply, then undo from the Copy / Move To section.

## Files touched
- `Packages/LHFinderKit` (FileOps, Core, SearchKit, ImageTools and tests), `App/*` (AppState, AppState+Transfer, AppState+Mailbox, ContentView, Views/Transfer*), `Extensions/FinderSyncExt/FinderSync.swift`, `docs/api-spec.md`, `.ai/decisions.md`. No protected file changed in this chunk except `.ai/decisions.md` (not protected) and none of `project.yml`, entitlements.

## Risks and surprises
- The extension target imports only `Core`, which now includes SQLite code. Memory cost of that in the extension is unmeasured.
- `Task.detached` runs the transfer; cancel from the UI is not wired (the module supports cancellation).

## Next steps (in order)
1. Owner click-through (see decisions above); then decide on N1, N5 and wiring cancel.
2. Remaining m2 items: Drop Tray persistence (S06), Find files hotkey (S10, needs the KeyboardShortcuts dependency in `project.yml`, a protected file: ask), Quick Look extensions and Preview (S11), image and PDF basics (S13, S14).
3. Then run `/replica-test` and `/replica-diff` (phase gate), and write the m2 handoff.

## How to resume
- Read: `.ai/status.md`, `.ai/decisions.md`, this file.
- Run: `make check`, `make build`, `make run`.
- Start with: the owner click-through result.

## Sign-off
- qa-engineer: partial (module tests pass; UI click-through pending)
- security-reviewer: reviewed; S1, S3, S4, S5, S6 fixed, S2 not reproducible, N1 to N5 open (listed above). Not re-reviewed after the fixes.
- tech-lead: pending
