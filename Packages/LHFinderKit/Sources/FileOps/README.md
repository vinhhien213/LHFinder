# FileOps

Status: started in milestone 0. Owner role: macos-engineer.

## Purpose
File operations that change the file system, always safe and undoable.

## Public contract
- `RenamePair`, `BatchRename.preview(files:pattern:start:)` : pattern tokens `{n}` and `{name}`; `/` and `:` become `-`.
- `BatchRename.rename(_:)` : two-phase rename with rollback. Rejects duplicate destinations and existing files before moving anything. Returns the pairs that changed; undo = rename the reversed pairs.

- (`PathFormats` now lives in Core so the Finder extension can use it.) `PathFormats`: `path`, `name`, `escapedPath` (backslash-escaped for pasting unquoted), `cdCommand` (a folder enters itself, a file its parent; single quotes escaped), `lines`. Pure string work.

- `DuplicateFinder.scan(_:)` groups regular files with identical content (size first, then SHA-256; hidden files, symlinks, packages and empty files skipped; at most 50,000 files; honors task cancellation). `DuplicateFinder.trashExtras(of:keeping:trash:)` moves all but the chosen file to the Trash and returns where they went; a keeper outside the group trashes nothing.

- `JunkScanner.scan(folder:)` finds `.DS_Store`, `._*`, `Thumbs.db`, `desktop.ini` (does not follow symlinks or enter bundles); `scanUserLibrary(_:)` lists the app folders in `Library/Caches` and the files in `Library/Logs` with sizes; `trash(_:trash:)` re-checks every item (right name, right parent folder) and trashes none if one is refused. Scanning changes nothing. Note: Foundation hides `._*` files from `FileManager`, so the scan uses `readdir`.

- `StorageScan.scan(_:depth:)` returns a `StorageNode` tree (size on disk, children largest first) for a treemap or sunburst; folders deeper than `depth` are summed, symlinks are not followed, task cancellation is honored. Read-only.

- `HistoryUndo.undo(_:trash:)` undoes a recorded batch of `UndoEntry` (rename, move, copy): copies go to the Trash first, renames and moves go back through the two-phase rename. Every result must still exist (checked before any change). Not atomic if the Trash fails after some renames.

## Planned
Archives (7-Zip helper), folder sync, duplicates, storage scan. Each needs a contract here before code.

## Contract: Copy To / Move To (AGREED by the owner 2026-12-08, decision 15; screen S08). Status: `FileTransfer` implemented and tested; `FolderList`, the mailbox `destination` field and the UI are not built yet

Goal: from Finder, send the selected items to a favorite or recent folder, as a copy or a move, safely and undoably.

### Types (FileOps, no dependencies)
- `TransferKind`: `.copy`, `.move`.
- `ConflictPolicy`: `.keepBoth` (default; new name `name 2.ext`, `name 3.ext`, ...), `.skip`, `.replace` (the existing file goes to the Trash first, never deleted).
- `TransferItem { source, destination, replacedTrashURL?, trashedSourceURL?, fingerprint? }`: one resolved operation. `perform` fills the optional fields; `undo` needs them (restore the replaced file, restore a cross-volume source, detect edits).
- `TransferPlan { kind, items: [TransferItem], skipped: [URL] }`: what will happen; shown to the user before anything runs.
- `FileOpsError` (typed, message names the file and what to do): `.sourceMissing`, `.destinationNotAFolder`, `.destinationNotWritable`, `.insideItself`, `.sameFolder`, `.failed(item, underlying)`.

### Functions
- `FileTransfer.plan(sources:into:kind:onConflict:) throws -> TransferPlan`. Pure preview, touches nothing. Fails the whole batch, before any change, when: a source is missing; the destination is not a writable folder; a folder would go into itself or its own subfolder; a move targets the folder the item already lives in (`.sameFolder`). Duplicate sources are dropped.
- `FileTransfer.perform(_:) throws -> [TransferItem]`. Runs the plan item by item and returns what was done. If item N fails, items 1...N-1 are rolled back (copies go to the Trash, moves are moved back) and the error is thrown, so a batch is all-or-nothing. If the rollback itself fails, `perform` throws `.rollbackIncomplete(urls)` listing what is left behind, so the app never reports a clean rollback it did not achieve. Checks `Task.isCancelled` between items and rolls back the same way.
- `FileTransfer.undo(_:kind:) throws`. Copy: the created copies go to the Trash. Move: items are moved back to their original folders. Refuses (typed error) if a created file was changed or is gone, rather than guessing.

### Behavior rules
- Never overwrites and never deletes. `.replace` moves the old file to the Trash, and its Trash location is recorded so undo can restore it.
- Folders are copied recursively; symlinks are copied as symlinks, not followed; permissions and modification dates are kept (`FileManager` behavior, to be confirmed by tests).
- A move across volumes is copy then Trash of the source, never a bare delete.
- `Trashing` is a protocol (`SystemTrash` is the default) so tests never touch the real Trash. `perform` takes `onItemDone` for progress.
- A name used twice inside one batch always gets a new name, whatever the policy.
- Synchronous API. The app calls it from a background `Task`; progress and cancel are the Controller's job.

### History (Core.OperationHistory, existing kinds)
One batch id per transfer. `copy` or `move` row per item (`src`, `dst`). A replaced file adds a `delete_to_trash` row (`src` = original path, `dst` = its Trash path). `markBatch(_, as: .undone)` after a successful undo. History writes are best effort and must not fail the operation.

### Favorite and recent folders (Core, new `FolderList`, SQLite tables already in `replica/schema-local.sql`)
- `favorite_folders` (path unique, `sort_order`, optional bookmark) and `recent_folders` (path unique, `last_used_at`).
- API: `favorites()`, `addFavorite(_:)`, `removeFavorite(_:)`, `moveFavorite(from:to:)`, `recents(limit:)`, `touchRecent(_:)`. Recents keep the 10 newest. Missing folders are returned flagged so the UI can grey them out; they are not deleted silently.
- The app writes, the Finder extension only reads.

### Finder flow (extension-engineer, Core + Extensions)
1. Context menu shows "Copy To" and "Move To" submenus built from `favorites()` and `recents(limit: 5)`, plus "Other...".
2. The extension writes a mailbox request: new actions `copy-to` and `move-to`, with a new optional field `destination` (one absolute path; absent for "Other...", the app then asks). `MailboxValidator` requires a present `destination` to exist and be a folder; paths limits stay the same. `docs/api-spec.md` is updated in the same change.
3. The app opens a confirmation sheet listing the plan (sources, destination, conflicts) and runs it only after the user presses Apply, same trust rule as Batch Rename.
4. "Other..." opens a folder picker in the app, then adds the folder to recents.

### Tests required before it is done
Copy and move happy paths; folder recursion; each conflict policy; keepBoth naming sequence; source missing fails before touching anything; folder into itself rejected; same-folder move rejected; failure on item 3 of 5 rolls back items 1 and 2 (copy and move); undo of copy and of move; undo refused when the created file changed; cancel rolls back; symlink stays a symlink; `FolderList` order, recents cap and missing-folder flag; mailbox validator rejects missing or non-folder `destination`.

### Not in this contract
Copy progress UI, merging two folders with the same name (v1 treats it as a conflict on the folder name), cloud or remote destinations (Quick Share, milestone 6).

## Rules
- Depends on nothing (and not on `Core` yet). Callers record operations in `Core.OperationHistory`.
- Never overwrite; never delete (Trash only); fail the whole batch before touching a file when a conflict is detectable.
- Do not add to a file past 300 lines; split by responsibility.

## Tests
`Packages/LHFinderKit/Tests/FileOpsTests` (6 `BatchRename` tests and 22 `FileTransfer` tests). Not covered: a move across two volumes (no second volume in the test environment) and the real `SystemTrash`.

- `Treemap.layout(sizes:in:)` : squarified treemap cells (`TreemapCell`) with areas proportional to sizes; used by the Cleanup storage view.

- `ZipArchiver.compress(_:to:)` and `extract(_:to:)` (system `zip` and `ditto`; never overwrites; extraction refuses absolute or `..` entries before writing anything; FileOps now depends on Core for `ZipListing`). 7z is still blocked on the 7-Zip helper.
- `SevenZipArchiver.compress/extract/entries` (bundled `7zz` passed in as `helper`; same safety rules as ZipArchiver). The helper path comes from `Core.HelperLocator.url(for: "7zz")`. Helpers and their licenses are in the repo `Helpers/` folder (`Helpers/NOTICE.md`).
