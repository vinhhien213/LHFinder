# Product requirements: LHFinder

Status: skeleton. Facts come from `README.md`, `replica/recon.md`, `replica/features.csv`, `replica/architecture.md`. Lines marked **OWNER** need the owner's decision.

## 1. Problem and purpose
macOS Finder lacks many everyday tools (batch rename, quick sharing, window preview, capture, PDF and image helpers). LHFinder is an open-source companion that adds them through a Finder toolbar button, context menu and menu bar icon, working on the user's own Mac. It rebuilds features and flows only, with its own code, name and design. **OWNER:** confirm this statement.

## 2. Users
- **OWNER:** who is the primary user (Vietnamese Mac users? developers? photographers?) and what is the main job to be done? Not stated in the repo.

## 3. Goals
1. A usable core: Finder actions (rename, copy/move, preview), capture and OCR, window tools. Feature list and priority: `replica/features.csv` (must / should / could).
2. Safe by default: previews, undo, no overwrite, local processing.
3. Easy to build and contribute to by humans and AI agents (`.ai/`).

## 4. Non-goals
- No payments, licences or trial (open source, MIT).
- No App Store or notarized distribution for now (no paid Apple Developer account); internal builds from source.
- No copying of mFinder's code, logo, copy, screenshots or private APIs.
- No central hosted service; Quick Share is self-hosted by whoever uses it.

## 5. Scope by milestone
| milestone | outcome |
| --- | --- |
| 0 | Xcode project, shared package, signing spike (done; two manual checks pending) |
| 1 | Finder menu sends files to the app; Batch Rename with undo end to end |
| 2 | Drop Tray, Copy/Move To, Quick Look extensions, Preview viewer, Find files |
| 3 | Screenshot with annotation, Screen OCR, recording |
| 4 | Dock Preview, window switcher |
| 5 | One-command internal build, notices, helper binaries |
| 6 | Should-have tools, Quick Share Worker |
| 7 | Could-have tools, Folder Lock |

## 6. Requirements
Functional: see `replica/features.csv` (93 rows, 17 must). Non-functional:
- macOS 14 or later; Apple Silicon and Intel **OWNER:** confirm Intel is required.
- Vietnamese and English UI.
- Performance targets: **OWNER** (none defined yet).
- Privacy: files leave the Mac only when the user runs Quick Share or Upload To.

## 7. Success measures
**OWNER:** not defined. Suggested: parity score from `parity.py`, all must-haves done, no open S1/S2 bugs.

## 8. Risks
Free-team signing limits; permission (TCC) friction; window features are fragile; Folder Lock needs a real crypto design; licensing notices for helper binaries (7-Zip, LAME, libwebp). Details: `replica/architecture.md`.

## 9. Open questions
1. Quick Share model: self-hosted per user (proposed). Confirm.
2. ~~Make the repository public~~ Decided 2026-12-08: private until the app is finished; public only when the owner says it is complete (`.ai/decisions.md` #13).
3. Primary user and success measures (above).
