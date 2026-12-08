# LHFinder architecture (working view for agents)

The approved plan and the reasoning are in `replica/architecture.md`. This file is the day-to-day contract: layers, data flow, module rules. If the two disagree, stop and ask the owner.

## 1. Layers (mapped to a macOS app)

| layer | what it is here | may do | must not do |
| --- | --- | --- | --- |
| **Controller** | SwiftUI `View` + `ObservableObject` view model in `App/`; entry points of extensions in `Extensions/` (`FinderSync`, `PreviewProvider`) | read user input, call Services, show state and errors, write a mailbox request | contain business rules, touch the file system or SQLite directly |
| **Service** | Business logic inside a module (`Packages/LHFinderKit/Sources/<Module>/Service`) | plan and validate work, orchestrate Repositories, return typed results and errors | import SwiftUI/AppKit (unless the module is UI/system by nature), know about windows or menus |
| **Repository** | Access to the outside world, behind a protocol (`.../Repository`): SQLite, `FileManager`, Keychain, `UserDefaults`, ScreenCaptureKit, Accessibility, network | do the I/O | hold business rules, call a Controller |
| **Types** | Plain models and errors (`.../Types` or next to their Service while a module is small) | be `Sendable`, `Codable` where they cross a process boundary | depend on any layer above |

Direction is one way: **Controller -> Service -> Repository**. Nothing calls upward. Tests replace Repositories with fakes.

## 2. Processes and trust boundaries

```
 Finder (user)
   |  right-click / toolbar / Services menu
   v
 +------------------------+    sandboxed, short-lived, tiny memory
 | FinderSyncExt / ActionExt |   reads selection only
 +------------------------+
   | 1. write <id>.json (atomic)       2. post Darwin notification
   v                                   com.lhfinder.app.mailbox
 +----------------------------------------------------------+
 |  App Group container  <TEAMID>.com.lhfinder.app            |
 |    mailbox/*.json      data/lhfinder.sqlite   settings     |
 +----------------------------------------------------------+
   | 3. app wakes, Mailbox.drain()
   v
 +------------------------+   NOT sandboxed (Accessibility, Apple Events,
 | LHFinder.app           |   any-path file operations, Keychain)
 |  Controller (AppState) |
 |     -> Service (module)|
 |        -> Repository   |--> files, SQLite (OperationHistory), Keychain,
 +------------------------+    system APIs
```

Rules for this flow:
- Extensions **only read the selection and write a request**. All work happens in the app.
- A request is `MailboxRequest { id, action, paths, createdAt }` (Core). Treat it as untrusted input: validate `action` against a known list and `paths` for existence and bounds.
- The mailbox is drained oldest-first; unreadable files are deleted so one bad file cannot block the queue.
- Quick Look extensions are read-only renderers; they never write.
- Planned: the app talks to one Cloudflare Worker for Quick Share only (`docs/api-spec.md`). Everything else works offline.

## 3. Modules

Each module is one SwiftPM target in `Packages/LHFinderKit`, with code, types and tests together, and a `README.md` that states its public contract.

```
Packages/LHFinderKit/
  Sources/<Module>/{Types, Service, Repository}/   (folders appear as the module grows)
  Tests/<Module>Tests/
  Sources/<Module>/README.md   <- public contract, owner, status
```

| module | status | responsibility |
| --- | --- | --- |
| `Core` | done | App Group paths, mailbox IPC and validator, `OperationHistory` and `FolderList` (SQLite), `TrayStore`, `DeepLink`, `MarkdownHTML`, `ZipListing`, list helpers |
| `FileOps` | done (code) | `BatchRename`, copy/move with plan and undo, duplicates, junk, storage scan and `Treemap`, `PathFormats`, history undo |
| `ImageTools` | done (code) | image export (JPEG, PNG, HEIC), `CullSession`, `ImageEditor` (rotate, flip, crop) |
| `PDFTools` | done (code) | merge, page edit, split, blank pages, reduce, OCR, images to PDF, crop and highlight |
| `SearchKit` | done (code) | `FileSearch`, `FileIndex` (SQLite FTS5) |
| `CaptureKit` | done (code, permission-bound parts unverified) | OCR, screenshot and window capture, `Annotator`, `ScrollStitcher`, `ScreenRecorder`, `CompanionRecorder`, `PermissionChecker` |
| `ProductivityKit` | done (code) | snippets, Keep Awake, Quick Controls, window layouts and Snap zones |
| `MediaTools` | done (code) | audio extraction and video compression |
| `WindowKit` | planned | Dock preview, window switcher (scope to be confirmed by the owner) |
| `ShareKit` | planned (blocked) | Quick Share client and remote connections |

**Dependency rules**
1. Modules depend on `Core` only. No module imports another feature module. If two need the same thing, move it down into `Core` or pass it in through a protocol.
2. `App/` may import any module. Extensions may import `Core` only (memory budget, sandbox).
3. No module imports `App/` or `Extensions/`.
4. A module's public API is what its README lists. Everything else is `internal`.
5. Cross-module needs go through the Controller (the app wires modules together), not through module-to-module calls.

## 4. Data

- **Local store:** one SQLite file `data/lhfinder.sqlite` in the App Group. Only the app writes; extensions read. Tables defined in `replica/schema-local.sql` (12 planned; `operation_history` exists). Times are epoch seconds (UTC). Vietnamese search must fold `đ -> d` before FTS5 (tested).
- **Settings:** `UserDefaults(suiteName:)` through `SharedSettings`.
- **Secrets:** Keychain, app only. Never in SQLite, UserDefaults, the mailbox or logs.
- **Server (later):** Cloudflare D1 + R2 behind one Worker; schema in `replica/schema-server.sql`.

## 5. Safety invariants (tests must protect these)

1. A batch file operation either completes fully or leaves every file as it was (two-phase rename, rollback).
2. No operation overwrites an existing file; overwrites keep a backup in the Trash.
3. Every mutating operation is recorded in `OperationHistory` and can be undone.
4. Originals are never modified by conversion tools; outputs are new files.
5. Extensions never crash the host and never block on I/O or the app.

## 6. Build and signing facts

XcodeGen (`project.yml`) generates `LHFinder.xcodeproj` (git-ignored). Signed with the owner's free Apple Development identity; team id only in `Local.xcconfig`. App Group `<TEAMID>.com.lhfinder.app` works without an embedded provisioning profile (verified in m0). TCC grants (Accessibility, Screen Recording) follow the code signature: always sign with the same identity. `make check` = secret scan + package tests; `make build` = signed Debug build.
