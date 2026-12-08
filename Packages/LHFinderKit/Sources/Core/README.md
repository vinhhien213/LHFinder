# Core

Status: done in milestone 0. Owner role: macos-engineer (mailbox contract with extension-engineer and tech-lead).

## Purpose
Shared foundation used by the app and by the extensions: where the App Group lives, shared settings, the extension-to-app mailbox, and the operation history.

## Public contract
- `AppGroup.rootURL()`, `AppGroup.directory(_:)` : container location from `LHAppGroupID` in Info.plist. Tests set `AppGroup.testingRoot`.
- `SharedSettings` : settings in the App Group's UserDefaults (`language` for now).
- `Mailbox.post(_:)`, `Mailbox.drain()`, `Mailbox.observe(_:)` and `MailboxRequest` : see `docs/api-spec.md` section 1.
- `OperationHistory` : SQLite table `operation_history` (`record`, `markBatch`, `recent`).
- `FolderList` : favorite and recent folders for Copy To / Move To (`favorites`, `addFavorite`, `removeFavorite`, `moveFavorite`, `recents`, `touchRecent`). Only real folders can be added; recents keep the newest 10; a folder that disappeared is returned with `exists == false`, never removed silently. The app writes (`init(path:)`); the Finder extension opens `init(readOnlyPath:)` (never creates or writes, 0.2 s lock wait) and passes `checkingExistence: false` so no file system call happens while its menu is built. Debt: its SQLite helpers duplicate `OperationHistory`'s; extract a shared helper when a third table class appears.
- `TrayStore` : remembers the Drop Tray paths between launches (`save`, `load` keeps only files that still exist, duplicates dropped).
- `DeepLink.parse(url)` : `lhfinder://open/<screen>` and `lhfinder://search?q=` only; unknown hosts, screens and empty queries return nil; the query is stripped of control characters and capped at 200. A link never runs an operation.
- `Array.moved(at:by:)` and `Array.removing(at:)` : reorder or drop one list row (clamped, safe on a bad index); used by the Merge PDFs list.
- `PathFormats` : `path`, `name`, `escapedPath`, `cdCommand`, `lines`; pure string forms of a path for copying (moved here from FileOps so the Finder extension can use it).
- `HelperLocator.url(for:bundle:extraFolders:)` : finds a bundled helper binary in `Contents/Resources/Helpers` (or extra folders); nil when missing or not executable.

## Rules
- Depends on nothing else in the project. Safe to import from extensions (keep it small).
- No secrets here, ever. No UI.
- Changing `MailboxRequest` or the history table means updating `docs/api-spec.md` / `replica/schema-local.sql` with the owner's approval.

## Tests
`Packages/LHFinderKit/Tests/CoreTests` (mailbox order and bad files, mailbox validation, history, settings, missing App Group, and 11 `FolderList` tests).
