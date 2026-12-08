# API specification

Status: skeleton. Two interfaces. Section 1 exists in code; section 2 is planned (milestone 6) and is not built.

## 1. Internal: extension to app (mailbox)

Implemented in `Packages/LHFinderKit/Sources/Core/Mailbox.swift`.

- Transport: JSON file `<id>.json` written atomically into `mailbox/` in the App Group container `<TEAMID>.com.lhfinder.app`, followed by a Darwin notification named `com.lhfinder.app.mailbox`.
- The app drains the folder oldest first and deletes every file it reads, including unreadable ones.
- Direction: extension -> app only. Extensions never read results back.

Request (`MailboxRequest`):

| field | type | notes |
| --- | --- | --- |
| `id` | string (UUID) | file name |
| `action` | string | must be one of the known actions below; unknown actions are ignored |
| `paths` | array of string | absolute paths; app validates existence and count |
| `destination` | string, optional | absolute path of the target folder; optional for `copy-to` and `move-to` (absent = the app asks the user to pick a folder), rejected for every other action |
| `createdAt` | number | epoch seconds, UTC; used for ordering |

Known actions (anything else is rejected and never executed):

| action | sent by | meaning | paths |
| --- | --- | --- | --- |
| `spike-ping` | FinderSync (m0 spike) | status message only | 0 to 1000 |
| `rename` | FinderSync menu "Đổi tên hàng loạt…" (m1) | open Batch Rename with these items; the app never renames without the user pressing Apply | 1 to 1000 |
| `copy-to` | FinderSync menu "Copy To" (m2) | open a confirmation sheet to copy the items into `destination`; nothing runs until the user presses Apply | 1 to 1000 |
| `move-to` | FinderSync menu "Move To" (m2) | same, as a move | 1 to 1000 |
| `preview` | FinderSync menu, shown only for images, PDFs, video, audio and text | open the files in the app's Preview screen (read-only; no destination allowed) | 1 to 1000 |

Validation (Core `MailboxValidator`, done by the app before anything else):
- `action` must be a known action.
- Every path: non-empty, absolute (starts with `/`), at most 1024 UTF-8 bytes (macOS PATH_MAX), no NUL character, and must exist at validation time. Paths are standardized (`..` resolved) but symlinks are not followed (renaming renames the link itself). Duplicates are dropped.
- At most 1000 paths per request.
- `destination`: for `copy-to` and `move-to` it may be absent; when present it must be absolute, at most 1024 UTF-8 bytes, no NUL, and an existing folder; for any other action it must be absent. An invalid destination rejects the whole request, and the error never echoes the path. Requests written before this field existed still decode (the field is optional).
- `createdAt` must be within 10 minutes in the past and at most 60 seconds in the future, so a selection left while the app was closed, or a forged far-future timestamp, is never applied.
- One invalid path rejects the whole request. Errors never echo the path or action text into logs.
- The request is only a proposal: the app loads the items into Batch Rename and renames nothing until the user presses Apply. A new request keeps the undo of the previous batch. If several requests arrive together, the last one wins the list.

Transport limits (Core `Mailbox`): `post` accepts only ids made of letters, digits and `-` (at most 64 bytes), because the id is the file name. `drain` reads only regular files (never symlinks or FIFOs) of at most 2,000,000 bytes, at most 50 files per call; everything else in the folder is deleted unread. Any local process of the same user can still write to the folder, so the mailbox is not authenticated; these limits and the Apply step are the protection.

**TODO (tech-lead):** add each new action here before it is implemented.

Other internal entry: URL scheme `lhfinder://` is registered; no routes are defined yet. Treat all parameters as untrusted.

## 2. Quick Share Worker (HTTP), built in `worker/`

Self-hosted by each user on Cloudflare (Worker + R2 + D1). Single tenant. Auth on every `/v1` route: `Authorization: Bearer <secret>` (constant-time compare; a secret shorter than 16 characters makes the Worker refuse everything). `/s/...` is public. Data model: `replica/schema-server.sql`. Times are epoch seconds (UTC). Errors: `{"error":{"code","message"}}` with 400 bad input, 401 auth, 404 not found, 405, 409 wrong state or incomplete, 413 too large, 422 checksum mismatch, 500.

| method path | does | input | output |
| --- | --- | --- | --- |
| POST /v1/shares | create a pending share | `{files:[{name,size,sha256}], expires_in?}` (seconds, 60 to max) | 201 `{share_id, expires_at, uploads:[{index,path}]}` |
| PUT /v1/shares/{id}/files/{n} | upload file n through the Worker | raw body; `Content-Length` must equal `size`; R2 verifies sha256 | `{ok:true}`; 422 and nothing kept on mismatch |
| POST /v1/shares/{id}/complete | verify every file is stored, make ready; repeatable | none | `{url}` |
| GET /v1/shares | latest 200 shares | none | `{shares}` |
| PATCH /v1/shares/{id} | `{revoke:true}` deletes the files; or `{expires_at}` | | share |
| GET /s/{token} | public page listing files (escaped, CSP, no-store) | | HTML |
| GET /s/{token}/{n} | download one file as attachment, nosniff | | bytes |

Job: daily cron `expire_shares` marks overdue shares expired and deletes their files; expired or revoked links already return 404 at read time.
Limits are Worker vars (defaults: 100 MB per file, 50 files, 30 days max); see `worker/README.md`. No ZIP-of-everything download yet and no rate limiting in the Worker.
Versioning: breaking changes get `/v2`; `/v1` only gains fields.
