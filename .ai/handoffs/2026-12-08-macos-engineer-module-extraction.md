# Handoff: extract image, PDF, search and OCR logic into modules

- Date: 2026-12-08
- From: macos-engineer (Claude)   To: next macos-engineer / tech-lead
- Milestone / task: pre-milestone-2 cleanup (bring `AppState.swift` and `ContentView.swift` under 300 lines)
- Status: done

## Goal
Move the logic that lived in `App/AppState.swift` into SwiftPM modules, one commit per function, behavior unchanged, then split `ContentView.swift`.

## Done (with evidence)
- ImageTools `ImageConverter.convert` (`31eaed0`, 6 tests), PDFTools `PDFMerger.merge` with `PDFToolsError` (`ab8243c`, 4 tests), SearchKit `FileSearch.search` (`7b7a94a`, 7 tests), CaptureKit `TextRecognizer.recognize` with `CaptureKitError` (`f13d30f`, 3 tests), ContentView split into `App/Views/*` (`b1d2107`).
- Verified by: `make check` -> 49 package tests, 0 failures, secret scan passes on every commit; `make build` -> BUILD SUCCEEDED.
- Sizes: `AppState.swift` 354 -> 251, `ContentView.swift` 446 -> 45, largest new view file 80.
- Owner verified a real Finder right-click -> Batch Rename (rename succeeded). CI was re-enabled by the owner's decision.
- NOT verified: the screens (merge PDF, search, OCR, image export) were not clicked through in the running app after the refactor; only module tests and the build ran. Retina pixel size of exported images is untested. Vietnamese OCR quality is untested (only English text is in the test).

## Not done / unknown
- Behavior fixes kept out of the refactor commits (module READMEs list them): output suffix `-finderlab` -> `-lhfinder`; fold `đ` -> `d` in search; typed `ImageFormat` instead of `String`; run search and OCR off the main thread.
- GitHub Actions has never run successfully; the `macos-15` runner label is an untested guess. Nothing after `97375a0` is pushed.
- Quick Look `.md` rendering, persisted history/undo screen (S27): unchanged from the milestone 1 handoff.

## Decisions waiting for the owner
1. Approve `git push` of the local commits (this also triggers the first CI run).
2. Quick Share model at milestone 6 (self-hosted per-user Worker proposed).
3. PRD items marked OWNER in `docs/prd.md`.

## Files touched
- `Packages/LHFinderKit/Package.swift`, four new module folders with tests, `App/AppState.swift`, `App/ContentView.swift`, `App/Views/*`.
- `project.yml` (protected): four dependency lines added (ImageTools, PDFTools, SearchKit, CaptureKit), same pattern as the existing ones, done in the owner's session with the permission prompt flow.

## Risks and surprises
- `docs/ROADMAP.md` still says FinderLab and predates the owner's decisions (no payments, no paid account). The approved plan is `replica/architecture.md` "Build order".
- Rule 4.2: new logic goes into modules first; `AppState` must not grow back past 300 lines.

## Next steps (in order)
1. Behavior-fix commits listed above (each with a failing test first).
2. Milestone 2 per `replica/architecture.md`: Copy To / Move To (S08, FileOps, contract in the README first), Drop Tray (S06) with persistence, Find files hotkey (S10), Quick Look extensions + Preview (S11), image and PDF basics (S13, S14). Then run `/replica-test` and `/replica-diff`.
3. Later milestones 3 (capture), 4 (windows, needs Accessibility), 5 (internal packaging), 6 and up (should/could-haves, Quick Share).

## How to resume
- Read: `.ai/status.md`, `.ai/decisions.md`, this file, `replica/architecture.md` (Build order).
- Run: `make check`, `make build`.
- Start with: the `đ` folding test in SearchKit (smallest behavior fix), or the Copy/Move To contract.

## Sign-off
- qa-engineer: pass for module tests and build (evidence above); UI click-through pending
- security-reviewer: not required (no new permissions, no new untrusted input)
- tech-lead: pending
