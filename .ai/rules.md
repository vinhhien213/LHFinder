# LHFinder: rules for every AI agent and human contributor

Read this first, then `.ai/architecture.md`, then `.ai/team.md`. The owner's global rules also apply: explain to the owner in Vietnamese; code, identifiers and code comments in English.

## 1. Working rules (all agents)

1. **Read before you write.** Read the module README, the code you will touch and its tests. State your assumptions. If something is unclear, ask the owner; do not guess.
2. **Smallest change that meets the goal.** Every changed line must trace to the task. Do not reformat, rename or move unrelated code. Mention unrelated dead code in the handoff; do not delete it.
3. **Never invent.** No made-up prices, endpoints, keys, file paths, decisions or API names. If the repo does not contain it, write "not in the repo" and ask.
4. **Verify, then report.** Every task ends with commands you ran (`make check`, `make build`) and their real result. Say what you did not test.
5. **Bugs: reproduce first**, write a failing test, fix, show the test passing.
6. **New feature or API: agree the contract first** (module README + `docs/api-spec.md`), then implement.
7. **Hand off in writing** at the end of every session (`.ai/handoffs/`, see `.ai/team.md`).

## 2. What AI must never do on its own

Needs the owner's explicit approval in this conversation, every time:

- `git push`, `git push --force`, changing repo visibility, creating or deleting remotes, tags or releases.
- `rm -rf`, deleting a directory of user data, or anything that deletes outside the build folder.
- Database migrations on real data; changing `replica/schema-*.sql` after it is approved.
- Granting system permissions, changing code-signing identity, or touching the Keychain.
- Printing, reading aloud, logging or committing a secret (API keys, tokens, passwords, `.env`, `Local.xcconfig`, private keys, provisioning profiles).
- Auto-committing. Agents stage nothing and commit nothing unless asked; the owner reviews the diff.

### Protected files (do not edit without asking the owner first)

| Path | Why |
| --- | --- |
| `LICENSE` | legal |
| `Local.xcconfig`, `.env`, any `*.p12 *.pem *.key *.provisionprofile` | secrets and signing; agents do not read or edit them |
| `**/*.entitlements`, `project.yml` | change sandbox, permissions and signing; wrong edits break extensions silently |
| `replica/schema-local.sql`, `replica/schema-server.sql` | approved data contract |
| `replica/architecture.md`, `replica/recon.md`, `replica/features.csv` | approved plan (progress columns in `features.csv` may be updated by the tech-lead) |
| `.gitignore`, `.githooks/`, `scripts/check-secrets.sh`, `SECURITY.md` | secret-protection controls |
| `.claude/settings.json`, `.claude/agents/` | agent permissions and roles (tech-lead proposes, owner approves) |

`.claude/settings.json` enforces this with permission prompts. Do not work around it.

## 3. Naming

- Swift API Design Guidelines. Types and protocols `UpperCamelCase`; functions, properties, enum cases `lowerCamelCase`; modules `UpperCamelCase` nouns (`FileOps`).
- A file is named after its main type (`BatchRename.swift`). One main type per file.
- Protocols describe a capability (`FileMoving`), implementations say how (`FileManagerMover`). Fakes for tests end in `Fake`.
- Errors: `enum <Module>Error: LocalizedError`.
- Tests: `<Type>Tests`, methods `test<Behavior>` (`testSwappingTwoNamesDoesNotOverwrite`).
- Extension bundle ids are `com.lhfinder.app.<name>`. App Group id comes from `LHAppGroupID` in Info.plist; never hard-code a team id.
- Branches `feat/<milestone>-<topic>`, `fix/<topic>`, `docs/<topic>`. Commits: `type(scope): summary` with types `feat fix refactor test docs build chore`, scope = module (`feat(fileops): add copy/move`). One logical change (one function or fix) per commit; every commit builds and passes `make check`. Never bypass the pre-commit hook (`--no-verify`): fix the cause or rename the false positive.

## 4. Style and size

- **Files under 300 lines.** Functions under about 40 lines. When a file nears the limit, split by responsibility, not by line count.
- **Known debt:** `App/ContentView.swift` (446) and `App/AppState.swift` (362) exceed the limit and hold logic that belongs in modules (image, PDF, search, OCR). Do not make them longer: when a task touches that logic, extract it into its module first (own commit), then change it.
- Prefer value types, `let`, and small protocols. No force unwraps (`!`) or `try!` outside tests. No global mutable state; pass dependencies in.
- Services contain no UI and import no SwiftUI or AppKit unless the module's job requires it (`MenuBarKit`, `WindowKit`, `CaptureKit`).
- Comments explain *why*, in English. No commented-out code. Public module API has a doc comment.
- Swift 5 language mode for now (`SWIFT_VERSION 5.0`); do not enable Swift 6 strict concurrency in the same commit as feature work.
- UI text goes through localization (String Catalog, `vi` and `en`) in new code. Existing hard-coded Vietnamese strings are debt: convert when you touch the screen.
- Dependencies: ask first. Allowed so far: `KeyboardShortcuts` (MIT) and helper binaries 7-Zip, LAME, libwebp (separate binaries with notices).

## 5. Error handling

- Throw typed errors from Services and Repositories; the Controller turns them into a user message. Never show raw error text for file operations without context (which file, what to do).
- **No silent failure.** `try?` is allowed only for best-effort side effects (for example writing history after the file operation succeeded) and the line must say so in a comment. Never use `try?` on the file operation itself.
- Destructive or mutating file operations: preview first, record in `OperationHistory`, support undo or move to Trash, never overwrite an existing file without a backup, and fail the whole batch before touching anything when a conflict is detectable (see `BatchRename`).
- Extensions must never crash or block: catch everything, log with `NSLog`/`os.Logger`, leave a mailbox request or do nothing.
- Logging: `os.Logger`, subsystem `com.lhfinder.app`. Never log file contents, passwords, tokens or full user paths at info level.
- Permissions (Accessibility, Screen Recording, etc.) are probed before use; a denied permission turns the feature off with an explanation, never a crash.

## 6. Security rules

- No secret in the repo, in logs, in commit messages, in docs or in agent output. Secrets live in the Keychain (app only), Worker secrets (Cloudflare CLI) or a local untracked `.env`.
- Extensions never read secrets. Only the unsandboxed app touches the Keychain.
- Run `make check` before every handoff. The pre-commit hook (`make setup` once) blocks `.env`, key files and secret-looking content.
- Input from outside the process (mailbox JSON, URL scheme `lhfinder://`, file names) is untrusted: validate, bound sizes, never build shell commands from it.
- If a secret ever reaches a commit or a push: stop, tell the owner, rotate the secret; do not just delete the line.

## 7. Definition of done

Code builds (`make build`), `make check` passes, new behavior has tests, module README updated if the public API changed, files under 300 lines (or debt noted), no protected file edited without approval, handoff written, `qa-engineer` and (for permissions, files, secrets, extensions) `security-reviewer` have signed off in the handoff.
