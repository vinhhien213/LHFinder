# Handoff: waves 1 to 3 (macos-engineer), 2026-12-08

Goal given by the owner: finish all must and should features so the app runs; note blocked items for one decision.

## Done (one commit per function, `make check` 289 tests green, `make build` succeeds)
- Wave 1 logic and screens: PDF tools, duplicates, junk, storage bars, history undo, snippets, Keep Awake, Quick Controls, HEIC, Cull, local index search with an Option+Space panel, menu bar launcher.
- Wave 2: Drop Tray persists (`TrayStore`), Permissions screen (`PermissionChecker`), Preview screen plus Services entry "Open with LHFinder Preview", `lhfinder://` links (`DeepLink`), FinderSync watches mounted volumes, Merge PDFs reorder/remove.
- Later in the same session: welcome tour, treemap, Markdown HTML renderer (extension wiring blocked), Snap Areas, PDF crop and highlight, screen recording to MP4 with optional system audio, screenshot annotation, manual scrolling capture.
- Wave 3 (code + unit tests of the parts that do not need permissions): screenshot, window capture, screen OCR (`ScreenCapture`, `ScreenshotFile`), Media Tools (`MediaConverter`), window placement (`WindowLayout`, `WindowMover`).
- The app launches without a crash and accepts `lhfinder://open/preview` (checked by hand).

## Not verified (the owner must click through)
History, Cleanup, PDF, Utilities, Cull, Quick Find (Option+Space), Preview, Permissions, Capture, Media Tools, the menu bar (including window placement), the Copy/Move sheet and the Finder submenu. The Services entry in Finder. The FinderSync read-only database inside the real sandbox. Capture and Accessibility features run only after the owner grants the permissions. Move across volumes and the real Trash are untested. OCR is tested on English text only.

## Open notes
- Security re-review after the fixes was not run; reviewer notes N1 (system-folder deny list for Move sources), N3, N4, N5 stay open.
- (Fixed) `PDFMerger.merge` now refuses an existing output and never overwrites an input.
- Cancel is not wired in the transfer UI.
- Media Tools live in CaptureKit because a new module needs a protected `project.yml` edit.
- CI has never run (runner `macos-15` is a guess). About 60 commits are local only; `git push` needs the owner's approval.

## Blocked: see `.ai/backlog.md` "Blockers the owner must resolve" (one list for a single decision).

## After the owner approved protected-file edits (project.yml)
Quick Look Markdown and ZIP, English String Catalog, global shortcuts (KeyboardShortcuts, fetched from GitHub by SwiftPM), microphone and webcam recording as separate files, MediaTools module. All unverified in the real UI. `git push` was declined for now.

Note: App/Info.plist is generated from project.yml. NSServices (both entries) now live in project.yml. Also added after the first approval: Dock/window preview, ZIP, Copy As, LHFinder Actions sheet.
