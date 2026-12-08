# Recon map: mFinder (macOS native) -> rebuild named LHFinder (open source, internal builds)

Scope: all 60+ tools, as listed on the public site (user's choice; skill advises narrowing, see Size)
For: the user's own product (user states mFinder is theirs / their company's). No rebrand step needed; recon from public pages only.
Date: 2026-12-08

## Sources

| # | source | URL | notes |
| --- | --- | --- | --- |
| 1 | marketing site (VI) | https://mfinder.vn/ | positioning, 60+ tools, FAQ section #hoi-dap |
| 2 | marketing site (EN) | https://mfinder.vn/en/ | full feature list, shortcuts, 7 FAQ answers |
| 3 | releases / changelog (PRIMARY, per owner) | https://api.github.com/repos/maclifevn/MFinder-Releases/releases | all 96 releases read, v1.3 (2026-07-30) to 2.2.184 (2026-12-08); README is one line |
| 4 | DMG supplied by owner | ~/Downloads/MFinder.dmg (v2.2.179 build 354, sha256 d4d2d07f...27d5) | mounted read-only, not run, no disassembly; metadata only (see Verification) |

Price found in release notes v1.7.0: one-time licence 199,000 VND, 7-day trial. Not available publicly: help center, App Store listing, real in-app screenshots. Release pages 2-10 not read.

## Core loop

A Mac user selects files in Finder (or hits a hotkey) and gets the right tool for that file type from a toolbar button, context menu or menu bar icon: preview, edit, convert, share, move, capture.

## Screens

Honest limit: this was built from marketing text, not the app. Screens are inferred from feature groups and release notes. Confirm against the real app (user owns it) before building.

| ID | screen | route / how to reach | purpose | key components | states seen |
| --- | --- | --- | --- | --- | --- |
| S01 | First run + permissions | first launch | start trial, grant Accessibility and Screen Recording | permission cards, trial start (needs internet once) | granted, denied (inferred) |
| S02 | Settings | menu bar icon | per-feature on/off, shortcuts, language | panes named in notes: Screen OCR, Search, Quick Look, Mouse > Buttons & gestures | per-pane |
| S03 | License / trial | in app | activate license, transfer between 2 Macs | key field, device list | trial, expired, active (inferred) |
| S04 | Menu bar popover | menu bar icon | launcher, Quick Controls, system monitor, Notes, Keep Awake | toggles, graphs | - |
| S05 | Finder toolbar / context menu | Finder toolbar button, right click | file-type specific actions | menu items (e.g. Create PDF from Images) | per selection type |
| S06 | Drop Tray | shake mouse or hold key while dragging | temp shelf for files | file tiles, Space preview, share actions | empty, filled |
| S07 | Quick Share / Upload To | from Finder, tray, screenshot | upload and copy link | destination list (Drive, OneDrive, SFTP, FTP, SMB, built-in), progress | uploading, done, error (inferred) |
| S08 | Copy To / Move To | context menu | pick favorite or recent folder | folder list | - |
| S09 | Batch Rename | context menu | pattern rename with preview, undo | pattern editor, preview table | - |
| S10 | Find / AI Search | Option+Space | search by name, content, meaning | groups: Top hit, Found inside files, Name matches; recent searches | before typing, results, index not built |
| S11 | MFinder Preview | Space / toolbar | preview and light edit | viewer, slideshow, edit tools | per file type |
| S12 | Cull Photo | from image selection | keep or reject photos by keyboard | grid, single, compare views, star rating | - |
| S13 | Image Tools | context menu | batch crop, draw, watermark, EXIF Frame, collage, compress, convert | tool tabs | - |
| S14 | PDF Tools | context menu | annotate, organize pages (thumbnail size slider), reduce size, OCR, protect, export, Images to PDF | tool tabs | - |
| S15 | Media / Audio Tools | context menu | convert, compress, trim, join, normalize, tags | waveform, queue | - |
| S16 | Screenshot overlay | Cmd+Shift+1 | region capture and annotate | annotation tools, action tray, Corner/Shadow controls | capturing, annotating |
| S17 | Scrolling capture | in capture | stitch frames | - | manual, auto |
| S18 | Screen recorder + editor | menu bar or hotkey | record and edit | countdown, webcam, click effects, trim, auto-zoom, speed, export | recording, editing |
| S19 | Screen OCR | Cmd+Shift+2 | text and QR from screen | result card (links, VietQR, Wi-Fi) | text, QR |
| S20 | Dock Preview / Peek | hover Dock icon | window thumbnails | thumbnails, Peek | - |
| S21 | Window switcher | Cmd+Tab | window tiles incl. other Spaces and displays | tiles | - |
| S22 | Snap Areas | drag window to edge | tiling zones per display | zone overlay | - |
| S23 | Disk tools | menu or context | duplicates, junk cleaner, folder sizes | scan results list | scanning, results |
| S24 | Folder Lock / Write protection | context menu | lock, encrypt, protect | password dialog | locked, unlocked |
| S25 | Folder Sync | menu | schedule two-folder sync | folder pickers, schedule | - |
| S26 | Notes | screen edge | quick notes with library | editor, colors | - |
| S27 | History / undo | menu | review renames and moves | list | - |

## Flows

```
F01 Preview then edit a file
    S05 -> S11 -> save (overwrite makes backup in Trash)
    happy path clicks: 2 (select, Space) - unverified
    edge: unsupported format, huge RAW, folder Quick Look off

F02 Share a file
    S05 or S06 -> S07 -> link copied
    edge: offline, SFTP auth fail, large file

F03 Capture and share a screenshot
    Cmd+Shift+1 -> S16 -> annotate -> copy/save/Quick Share
    edge: no Screen Recording permission, open menu popover captured

F04 Record the screen
    S18 record -> editor -> export MP4/HEVC/GIF

F05 OCR text or QR
    Cmd+Shift+2 -> S19 -> text copied or QR card
    edge: Wi-Fi password never shown or stored in clipboard history

F06 Batch rename with undo
    S05 -> S09 -> apply -> S27 undo

F07 Convert a PDF job (images to PDF, reduce size, OCR)
    S05 -> S14 -> new file written beside original

F08 Find a file anywhere
    Option+Space -> S10 -> open
    edge: content index not built yet

F09 Switch windows
    Cmd+Tab -> S21, or hover Dock -> S20

F10 Start trial and activate license
    S01 -> S03
    edge: no internet on first run, license on a 3rd Mac
```

## Components

| component | variants | states | used on |
| --- | --- | --- | --- |
| Finder toolbar button + menu | type-specific item sets | per selection | S05 |
| Menu bar item + popover | collapsed / expanded | - | S04 |
| Global hotkey | configurable | conflict | S10, S16, S19, S21 |
| Action-name toast card | on/off in settings | success, failure | mouse and window actions |
| Result card | link, VietQR, Wi-Fi | - | S19 |
| Annotation toolbar | arrows, shapes, text, numbers, highlight, blur | - | S16, S11, S14 |
| Progress / queue list | - | running, done, error | S07, S13-S15 |
| Permission prompt card | Accessibility, Screen Recording | granted, denied | S01 |

## Inferred data model

All guesses unless noted. App is local-first (FAQ: AI search, OCR and processing run on the Mac).

```
Settings       per-feature enabled flags, shortcuts, language, ui prefs
               evidence: FAQ 6, release notes (Settings > Mouse, Search, Quick Look, Screen OCR)
               confidence: high
License        key, device ids (max 2), trial_started_at, status
               evidence: FAQ 3-4
               confidence: medium
UploadDestination  type (gdrive|onedrive|sftp|ftp|smb|builtin), credentials ref (Keychain)
               evidence: Upload To section
               confidence: medium
FavoriteFolder / RecentFolder  path, last_used
               evidence: Copy To / Move To
               confidence: medium
FileOperationHistory  op (rename|move), from, to, at
               evidence: History & undo
               confidence: medium
SearchIndex    local file name + content (+ embeddings) index, built on demand
               evidence: AI Search release 2.2.176
               confidence: medium
SyncJob        folder A, folder B, schedule
               evidence: Folder Sync
               confidence: guess
Note           text, color, library
               evidence: Notes
               confidence: guess
ClipboardHistory  entries (Wi-Fi passwords excluded)
               evidence: release 2.2.184 mention
               confidence: guess
```

Relationships: License 1-n Device. UploadDestination 1-n upload job. Settings 1-1 per user.
Server side (their): license service and built-in Quick Share storage. Not observable; not public.

## Feature matrix

See `features.csv`. 89 rows: must 18, should 36, could 34, skip 1 (after DMG cross-check). Priorities (must / should / could) are my proposal from how prominently the site features each tool, not from usage data. Please review. One `skip` row (their hosted backend).

## Out of scope (cannot or should not be cloned)

- Their license server, customer data and hosted Quick Share storage (you build your own).
- Binary disassembly: not done. Only bundle metadata was read.
- Logos, copy and screenshots from the site (reference only).
- Anything in release pages 2-10 or paid-only details not public.

## Size

Screens 27, flows 10, entities ~9, 5 app extensions. Hard parts: Dock Preview / Cmd+Tab / Snap Areas (Accessibility + private-ish window APIs), screen recording + editor, scrolling capture stitching, PDF editing and verified compression, local AI search index, Office-to-PDF without Office, Folder Lock encryption, notarized signed distribution outside the App Store, license server. Size: **XL**. Skill advice: rescope. Suggested phasing if you accept: (1) Finder integration + files + rename + preview, (2) capture + OCR, (3) windows, (4) PDF/image/media, (5) the rest.

## Verification against the DMG (2026-12-08)

Method: `hdiutil attach -readonly`, read Info.plist, entitlements, extension plists, bundled JSON catalogs and .strings. App never launched. Not done: disassembly, UI screenshots, runtime behaviour.

**Build facts (confirmed)**
- v2.2.179 build 354 (site and GitHub are at 2.2.184, so the DMG is 5 builds old). Min macOS 15.0. Bundle id `com.maclife.mfinder`. Developer ID signed and notarized (spctl accepted). Menu bar agent (`LSUIElement`). Sparkle 2.9.6 auto-update, appcast on maclifevn.github.io.
- Main app is NOT sandboxed (no app-sandbox entitlement); it has Apple Events, camera, audio-input and a keychain group `...secure-lock`. All 5 extensions ARE sandboxed and share one app group.
- 5 extensions: `MFinderSync` (FinderSync: toolbar + context menu), `MFinderActionExtension` (Services menu), `MFinderFolderPreview` (Quick Look folders), `MFinderMarkdownPreview` (Markdown/MDX/Quarto/RMarkdown plus archives zip, 7z, rar, tar.gz), `MFinderDeveloperPreview` (json, xml, csv, tsv, yaml, toml, log, swift, fonts, sqlite).
- Bundled helpers: `7zz` (7-Zip 26.02), `lame` (MP3 encoder). Office to PDF is done by AppleScript driving Word, Excel and PowerPoint (needs those apps).
- URL schemes: `mfinder://`, a Google OAuth scheme and `msauth.com.maclife.mfinder` (Drive and OneDrive sign-in).
- Languages: en and vi. 1298 UI strings.
- Permissions in the welcome catalog: Finder extension (required), Quick Look (required), Accessibility (required), Screen Recording (required), Office automation (info), Finder Actions, Cloud, Automation, Toolbar (optional).
- Welcome tour: 25 feature cards in 7 categories (Photos, Documents and files, Windows, Screen capture, Video and audio, Collect and share, Utilities) and 6 personas.

**The site matches the app on:** Cull Photo, Preview, Image/PDF/Office/Media/Audio tools, Batch Rename, archives, Search, Dock Preview, App Switcher, Snap Areas, Notes, capture, Screen OCR, recording, Drop Tray, Quick Share, Folder Sync, Quick Control, Menu Bar Icons, Folder Lock, Mouse. Shortcuts confirmed: Cmd+Shift+1, Cmd+Shift+2, Cmd+Tab, Cmd+Option+N.

**In the app but NOT on the site (added to the matrix):** Snippets (63 strings), Clipboard History panel, Remote Connections, Displays panel, Eject disks, recording with keystroke overlay, mic, system audio, webcam track, 96-model mouse catalog, Services menu, keyboard-clean mode.

**On the site but NOT confirmed in 2.2.179 strings (marked "verify in app"):** find duplicates, clean junk, open Terminal here, create new file, copy paths, write protection, and the folder size analysis (partly: a storage panel exists). They may use other wording or ship in builds 2.2.180 to 2.2.184. Treat as unconfirmed, not absent.

**Corrections to the first recon:** recording is labelled "Preview" (beta) in the menu; Find files is a user-set shortcut (Settings > Search), not a fixed Option+Space; QR/barcode reading arrived in 2.2.184, after this DMG.

**Third-party code in the app (from its own Licenses folder).** Several features adapt open-source projects: Rectangle (Snap Areas), DropKit (tray), Hidden Bar, Stats, Radix, Noty, OnlySwitch, Crisp, TRex (OCR reference), LinearMouse and libratbag (mouse). Mostly MIT, plus Apache-2.0 (swift-markdown), LAME (LGPL) and 7-Zip (LGPL with unRAR restriction), libwebp (BSD), libjpeg-turbo. A rebuild that reuses any of these must carry the same notices. Note for the clean-room step: the build skill writes fresh code, so reusing these needs a deliberate decision.

## Update from the full GitHub release history (2026-12-08)

- 96 releases, 2026-07-30 to 2026-12-08. Key milestones: v1.3 Sparkle + search preview; v1.6.0 Finder Action Extension, Services entry, Automation fallback for cloud selections; v1.7.0 Cmd+Tab window preview and **one-time licence 199,000 VND**; v2.0 Analyze Storage, Quick Share (multi-file link, expiry, auto-ZIP), control center, notch icon tray; v2.1.0 MFinder Preview viewer; v2.2.x polish.
- Now confirmed by two sources: duplicate detection, Copy Paths, Analyze Storage, Snippets (plus image snippets), Quick Share details.
- Still unconfirmed by both the DMG and all release notes: clean junk, open Terminal here, create new file, write protection. Likely site-only claims; ask the owner.
- Hosted Quick Share exists (links with expiry) so a small backend is required: object storage + link table + expiry job. Licence server: activation usage refresh from a "server response" confirms one exists.

## Owner decisions, 2026-12-08 (applied)

macOS 14 minimum, Cloudflare backend, no payments (open source), use 7-Zip/LAME/libwebp helpers, KeyboardShortcuts library, no paid Apple Developer account (internal builds), name LHFinder, bundle id `com.lhfinder.app` (changed from com.lhfinder.com). Effect on this map: S03 (licence/trial screen) dropped; features for licence, trial, Sparkle updates and safe-update are `skip`; Quick Share becomes a self-hosted Worker (should, not must). See `architecture.md`.
