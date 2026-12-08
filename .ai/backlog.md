# Backlog: all must and should features

Source: `replica/features.csv` (priority must or should, not `skip`). The wave is a proposal by macos-engineer. Update the status column at the end of every chunk; a feature is "done" only when it has tests, a module README and, where it has UI, an owner click-through.

Status values: `todo`, `in progress`, `code done` (tests pass, UI not verified by the owner), `done`, `blocked`.

## Wave 1: logic with automated tests (do first)

| feature | area | priority | status |
| --- | --- | --- | --- |
| Copy To / Move To favorite and recent folders | files | must | code done |
| Batch Rename with pattern + preview + undo | finder extras | must | done |
| AI Search by name / content / meaning with local index (Top hit / Found inside / Name matches) | search | should | code done (local index and Option+Space panel; semantic "meaning" search not built) |
| Copy paths / filenames / cd commands / escaped paths | finder extras | should | code done (Tray menu and a Finder Copy As submenu; PathFormats moved to Core) |
| Find duplicates (move extras to Trash) | finder extras | should | code done (Cleanup screen) |
| Clean junk files (scan then Trash) | finder extras | should | code done (Cleanup screen) |
| History and undo for renames and moves | finder extras | should | code done (History screen; click-through pending) |
| Cull Photo (P keep / X reject / stars / compare two / grid view) | photos | should | code done (screen; click-through pending) |
| Batch compress / resize / convert images (HEIC JPEG WebP) | photos | should | code done (JPEG, PNG, HEIC; WebP blocked on libwebp helper) |
| PDF Tools: annotate highlight edit text reorder crop split remove blank pages | pdf | should | code done (page tools, split, blank pages, crop, highlight; edit text and free annotation todo) |
| PDF compression (Reduce Size) with verification | pdf | should | code done (screen) |
| OCR to make scanned PDFs searchable | pdf | should | code done (screen) |
| Create PDF from images | pdf | should | code done (screen) |
| Quick Controls (Dark Mode / mute / auto-hide Dock / hide desktop icons) | menu bar | should | code done (screen; not tried against real settings) |
| Keep Awake for a duration or indefinitely | menu bar | should | code done (screen and menu bar; click-through pending) |
| Snippets: saved text in folders, compact menu at the text cursor, import from file | productivity | should | code done (store, screen, menu bar copy; cursor menu needs Accessibility) |
| Analyze Storage: Sunburst and Treemap, scan history, reviewed cleanup | finder extras | should | code done (treemap in the Cleanup screen; sunburst and scan history todo) |
| Merge PDFs: drag files or folders, reorder, remove | pdf | should | code done (reorder up/down and remove in the list; drag to add still todo) |

## Wave 2: app, Finder and Quick Look wiring (tests for the logic, owner click-through for the rest)

| feature | area | priority | status |
| --- | --- | --- | --- |
| Finder toolbar button and context menu with tools matching the selected file type | finder integration | must | code done (menu and toolbar menu: rename, Copy To, Move To, Copy As for any selection; a type-aware preview entry for images, PDF, video/audio, text via the new `preview` mailbox action; unverified in Finder) |
| Quick Actions on iCloud Drive / USB / network / external drives | finder integration | must | code done (FinderSync now watches mounted volumes; unverified on real drives) |
| Menu bar icon with tool launcher | menu bar | must | code done (menu bar opens every screen; click-through pending) |
| Permission onboarding (Accessibility + Screen Recording) with per-feature on/off in Settings | onboarding | must | code done (Permissions screen with Open Settings; the per-feature on/off in Settings is still todo) |
| Interface in Vietnamese and English | settings | must | code done (English String Catalog for about 250 interface strings; status messages and interpolated text are still Vietnamese only; follows the system language) |
| Drop Tray (collect files while dragging; shake or hold key to open; Space preview) | files | must | code done (persists between launches; shake or hold-key open still todo) |
| Find files from anywhere (Option+Space) | search | must | code done (Option+Space panel, index; unverified) |
| Quick Look for ZIP | preview | should | code done (ZIP entry list in the QLMarkdown extension; unverified in Finder) |
| Quick Look Markdown and syntax-highlighted code | preview | should | code done (rendered HTML in the QLMarkdown extension; no syntax highlighting for code; unverified in Finder) |
| MFinder Preview: RAW / PSD / SVG / PDF / AI / EPS / HEIC / WebP / GIF + slideshow | preview | must | code done (QLPreviewView shows RAW, PSD, SVG, PDF, AI, EPS, HEIC, WebP, GIF with the system decoders; slideshow every 3 s; formats not individually tried) |
| Image editing in Preview (crop rotate draw text background removal signature; overwrite with Trash backup) | preview | should | code done (rotate, flip, save copy or overwrite with the old file in the Trash; crop exists in the module but has no UI; drawing is in the Capture annotator; background removal and signature todo) |
| Menu Bar Icons hide behind an arrow and auto re-hide | menu bar | should | code done (divider + arrow status items, auto re-hide after 20 s; toggle in the menu bar; unverified, no unit test because it is pure AppKit) |
| Welcome tour with 6 personas and 25 feature cards | onboarding | should | code done (13 feature cards shown once and from the toolbar; no personas) |
| Services menu: MFinder Actions... and Open with MFinder Preview | finder integration | should | code done (both entries, Open with LHFinder Preview and LHFinder Actions…, now declared in project.yml; Services not verified in Finder) |
| URL scheme mfinder:// and OAuth redirect schemes (Google, Microsoft) | integrations | should | code done (lhfinder://open/<screen>, lhfinder://search?q=; OAuth redirects blocked on client ids) |

## Wave 3: needs system permissions (Screen Recording, Accessibility, camera, mic); code and unit tests only, behavior unverified until the owner grants and tests

| feature | area | priority | status |
| --- | --- | --- | --- |
| Screenshot (Cmd+Shift+1) with annotate arrows shapes text numbers highlight blur | capture | must | code done (full screen, shortcut Cmd+Shift+1, annotation; region capture todo) |
| Window capture with shadow (Space during capture) | capture | should | code done (pick a window, no shadow option) |
| Scrolling capture (manual or auto stitch) | capture | should | code done (manual: add frames, stitch; auto-scroll todo) |
| Screen recording: screen / region / window + countdown + webcam + click effects | capture | must | code done (main display to MP4 only; region, window, countdown, webcam, click effects todo) |
| Recording editor: trim / auto-zoom / speed / export MP4 HEVC GIF | capture | should | code done (trim, speed, export MP4 H.264/HEVC and GIF in the Images & PDF screen; auto-zoom todo; not tried in the UI) |
| Screen OCR (Cmd+Shift+2) keeping lines and tables | capture | must | code done (full screen to clipboard; shortcut Cmd+Shift+2; no region) |
| Copy Text from images selected in Finder | capture | should | code done (menu bar item reads the images selected in Finder with Vision and copies the text; needs Automation; English text tested only) |
| Media Tools: convert / compress / resize / watermark video / extract audio | media | should | code done (extract audio, compress video; resize and watermark todo) |
| Dock Preview: hover Dock icon to see and open windows | windows | must | code done (opt-in toggle in the menu bar; hover a Dock icon shows that app's windows with thumbnails; needs Accessibility and Screen Recording; unverified) |
| Window Preview on Cmd+Tab incl. other Spaces and displays | windows | must | code done as a window preview panel on Option+Tab (all windows, thumbnails, click to focus); it does not replace the system Cmd+Tab and it lists only windows on the current Space; unverified |
| Snap Areas: drag to edge or corner to tile; custom zones per display | windows | should | code done (menu bar toggle, overlay, edge and corner zones; custom zones per display todo; unverified) |
| Window placement shortcuts (halves corners full custom) | windows | should | code done (13 layouts from the menu bar; global shortcuts Ctrl+Option+arrows, Return and C) |
| Recording: keystroke overlay, mic, system audio, separate webcam track | capture | should | partly done (system audio in the video; microphone and webcam as separate files; keystroke overlay todo) |

## Wave 4: blocked on an owner decision, a credential or a helper binary

| feature | area | priority | status |
| --- | --- | --- | --- |
| Quick Share: upload and copy a link (built-in service or own storage) | files | should | code done (worker/ Cloudflare Worker + client in Connections + section in Kết nối; self-hosted; NOT deployed, NOT tried against a real Worker) |
| Upload To Google Drive | files | should | code done (PKCE sign-in via loopback redirect, drive.file scope, upload into a LHFinder folder; owner's client id in project.yml; real sign-in NOT tried) |
| Upload To OneDrive | files | should | blocked |
| Upload To SFTP / FTP / SMB | files | should | code done (Connections module + Kết nối screen: curl for SFTP/FTP/FTPS, SMB via macOS mount; password in Keychain; NOT tried against a real server) |
| Compress ZIP and 7z; extract in place or to a folder | files | should | code done (ZIP with system tools, 7z with the bundled 7zz; in the Images & PDF screen) |
| Cut and paste files with Cmd+X / Cmd+V | finder extras | should | code done (Cmd+X / Cmd+V in Finder: event tap, Apple Events bridge, immediate move; opt-in toggle in the menu bar; needs Accessibility and Automation; NOT tried against a real Finder) |
| Remote Connections manager (saved SFTP/FTP/SMB servers) | files | should | code done (same screen; see docs/connections-contract.md) |
| Finder Automation fallback for cloud (File Provider) selections | finder integration | should | code done (menu bar "Lấy file đang chọn trong Finder" reads the selection with Apple Events for rename, Copy To, Move To, Tray, Preview; needs the Automation permission; not tried against a real iCloud folder) |

## Blockers the owner must resolve

- Quick Share model (decision 6), Google Drive and OneDrive need OAuth client ids that only the owner can create (never invented), SFTP/FTP/SMB need a library or helper choice.
- 7z needs the 7-Zip helper binary (decision 7): download and notice not done yet. ZIP can use the system tools.
- Screen Recording, Accessibility, camera and microphone permissions are granted by the owner; features in wave 3 stay unverified until then.
- Cut and paste with Cmd+X / Cmd+V in Finder needs a keyboard hook (Accessibility); contract not agreed yet.
- Interface in Vietnamese and English: needs a project.yml edit (knownRegions/developmentLanguage, protected file) and a scope decision. All strings are Vietnamese literals today; a String Catalog with English for the sidebar and titles is a half step.
- A MediaTools module: Media Tools currently live in CaptureKit; a new module needs a project.yml dependency line (protected file).
- Global shortcuts for window placement, Screen OCR and screenshots need the `KeyboardShortcuts` library (decision 7 approved the library; adding it edits Package.swift and project.yml).
- Dock Preview, Cmd+Tab preview, Snap Areas drag zones and screen recording (with webcam/mic/system audio) need Accessibility or Screen Recording plus private-ish window APIs; not started, owner should confirm the scope before they are built.
- Quick Look Markdown rendering: one line in `project.yml` (QLMarkdown target needs `- package: LHFinderKit` with product Core) so `PreviewProvider` can return `MarkdownHTML.page(...)` as HTML. Quick Look for ZIP and code highlighting need the same kind of extension target.
- Dock Preview, Cmd+Tab window preview, Menu Bar Icons hide, image editing in Preview, and recording with webcam, mic and system audio were not built: they rely on Accessibility/Screen Recording and fragile window APIs, so the owner should confirm scope before they are attempted.
- Done after the owner approved editing protected files: QLMarkdown now depends on Core, `developmentLanguage: vi` plus the String Catalog, `KeyboardShortcuts` package, `MediaTools` module, camera and microphone usage strings. No entitlements were changed: the app is not sandboxed. The owner declined `git push` for now.
- Lesson: App/Info.plist is generated by XcodeGen from project.yml. Edit properties in project.yml, never the plist (an earlier NSServices edit made only in the plist was silently lost).
- Owner decisions recorded: Quick Share and uploads are deferred ("để sau"); helper binaries were downloaded (7-Zip 26.00, libwebp 1.6.0 arm64; see Helpers/NOTICE.md); Cut/Paste will use real Cmd+X/Cmd+V once the contract is approved.

- Security review (subagent) found 3 blockers and several should-fix items; all fixed with tests: ZIP extract now checks every entry (not the first 5000), refuses symlinks, caps entries (100000) and declared size (50 GB), cleans a half-made folder; 7z listing parsed by blocks with symlink and ambiguous-name refusal; Finder selection no longer resolves aliases and refuses symlinks; moves refuse system and top-level user folders (`FileOpsError.protectedItem`, closes N1); Cut/Paste work runs off the event tap and unknown focus passes the key to Finder; Preview inputs capped at 500. Still not tried against a real Finder.
- Owner decision 2026-12-09: customers sign in with their own accounts. SFTP/FTP/SMB built that way. Google Drive and OneDrive still need an OAuth client id registered by the owner (Google Cloud, Microsoft Entra); Quick Share needs the owner to confirm the Worker API. Neither is invented. See docs/connections-contract.md.
- Owner decision 2026-12-09: Quick Share model is the architect's call. Chosen: self-hosted Worker + R2 + D1 per user, files uploaded through the Worker with sha256 verified by R2, bearer secret in Keychain, https only. Deploying it needs the owner's or customer's Cloudflare login (steps in worker/README.md); not done.
- Google Drive: owner created the Desktop OAuth client (id in project.yml as LH_GOOGLE_CLIENT_ID, public). Open risk: Google's token endpoint may demand the client secret for a Desktop client even with PKCE; if the first real sign-in says "client_secret is missing", the owner must give it (it goes in uncommitted Local.xcconfig, never in git). Publishing status is still Testing (7-day sign-in, 100 users) until the owner publishes. OneDrive still waits for the Microsoft client id.
