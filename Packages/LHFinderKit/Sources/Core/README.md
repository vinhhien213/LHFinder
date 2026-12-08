# Core

Status: done in milestone 0. Owner role: macos-engineer (mailbox contract with extension-engineer and tech-lead).

## Purpose
Shared foundation used by the app and by the extensions: where the App Group lives, shared settings, the extension-to-app mailbox, and the operation history.

## Public contract
- `AppGroup.rootURL()`, `AppGroup.directory(_:)` : container location from `LHAppGroupID` in Info.plist. Tests set `AppGroup.testingRoot`.
- `SharedSettings` : settings in the App Group's UserDefaults (`language` for now).
- `Mailbox.post(_:)`, `Mailbox.drain()`, `Mailbox.observe(_:)` and `MailboxRequest` : see `docs/api-spec.md` section 1.
- `OperationHistory` : SQLite table `operation_history` (`record`, `markBatch`, `recent`).

## Rules
- Depends on nothing else in the project. Safe to import from extensions (keep it small).
- No secrets here, ever. No UI.
- Changing `MailboxRequest` or the history table means updating `docs/api-spec.md` / `replica/schema-local.sql` with the owner's approval.

## Tests
`Packages/LHFinderKit/Tests/CoreTests` (5 tests: mailbox order and bad files, history, settings, missing App Group).
