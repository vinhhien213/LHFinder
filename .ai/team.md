# The AI team

Six roles, each a Claude Code subagent in `.claude/agents/`. They work like a small professional team: one plans, two build, one tests, one reviews security, one owns the future server. The **owner** (a human) approves scope, protected files, commits and pushes.

## Roles

| agent | owns (writes) | does not touch | signs off |
| --- | --- | --- | --- |
| `tech-lead` | `.ai/`, `docs/`, milestone plans, module READMEs, progress in `replica/features.csv` | production code (reviews it, does not write it) | scope, architecture fit, "done" |
| `macos-engineer` | `Packages/LHFinderKit/Sources/*` (Service, Repository, Types), `App/` | `Extensions/`, entitlements, `project.yml` | feature code |
| `extension-engineer` | `Extensions/*`, mailbox contract in `Core` (with tech-lead) | app UI, module business logic | extension behavior and sandbox fit |
| `qa-engineer` | all `Tests/`, `Makefile` test targets, `.github/workflows/` | production code (reports defects) | tests and verification evidence |
| `security-reviewer` | nothing (read-only); writes findings into the handoff | everything | secrets, permissions, file safety, sandbox |
| `backend-engineer` | `worker/` (not created yet), `docs/api-spec.md` server part | the macOS app | Worker and API (milestone 6) |

If a task needs a file you do not own, hand it to the owner agent in writing; do not edit it yourself.

## How a task moves (every milestone follows this)

1. **Plan** (`tech-lead`): reads the milestone in `replica/architecture.md`, writes a task brief in a handoff file: goal, scope, files, acceptance checks, risks, which protected files might need approval. The owner approves.
2. **Contract** (`tech-lead` + builder): for a new module or API, update the module README / `docs/api-spec.md` first.
3. **Build** (`macos-engineer`, `extension-engineer`): small steps, tests alongside code, no protected files without approval.
4. **Test** (`qa-engineer`): reproduces bugs, adds missing tests, runs `make check` and `make build`, records the real output.
5. **Review** (`security-reviewer`): required whenever a change touches file operations, permissions, Keychain, secrets, extensions, entitlements or network.
6. **Accept** (`tech-lead`): checks the definition of done (`.ai/rules.md` section 7), updates progress, writes the closing handoff.
7. **Owner**: reads the diff, approves commit, then approves push. Agents never do either on their own.

Parallel work is fine when write-ownership does not overlap (for example `extension-engineer` on `Extensions/` while `macos-engineer` works in a module). Never run two agents on the same file.

## Handoffs (work-session handover)

A handoff is a short file that lets the next agent, or the next session, continue with no memory of the last one. Context windows are finite, so hand off in **chunks**: write one at the end of every work chunk (a function, a fix, a milestone step), every session, and whenever work moves from one role to another. Also update `.ai/status.md` (one-page snapshot) and, when the owner decides something, `.ai/decisions.md`. A new session reads status, decisions, then the newest handoff, and needs nothing else to continue.

- Location: `.ai/handoffs/YYYY-MM-DD-<from-agent>-<topic>.md`. Start from `.ai/handoffs/TEMPLATE.md`.
- Required: goal, what is done (with the commands and results that prove it), what is NOT done or NOT verified, decisions waiting for the owner, files touched, next steps in order, how to resume.
- Honest status only: "verified", "not verified" or "unknown". Never write "should work".
- Never put secrets, tokens, team ids or personal data in a handoff.
- The newest handoff for a topic supersedes older ones; do not edit old handoffs, write a new one.
- `.ai/handoffs/README.md` keeps the index; the tech-lead updates it.

## Definition of Ready (before building)

Task brief approved by the owner; acceptance checks written; affected module README up to date; no unanswered owner question that blocks the work.

## Definition of Done

See `.ai/rules.md` section 7. In short: builds, `make check` green, tests for new behavior, docs updated, protected files untouched without approval, security review done when required, handoff written.

## Escalation

Stop and ask the owner when: a protected file must change; a permission, signing or secret question appears; the plan in `replica/` conflicts with what the code allows; two roles disagree; or a verification fails twice for the same reason.

## Using the team

In Claude Code, name the agent in the request: "Use the tech-lead agent to plan milestone 1", "have the qa-engineer agent run `make check` and report", "ask the security-reviewer agent to review this diff". Agents inherit the owner's global rules (Vietnamese explanations; code and identifiers in English).

## Current milestone map

0 foundation (done) -> 1 Finder-to-action slice (Batch Rename via FinderSync) -> 2 files and preview -> 3 capture -> 4 windows -> 5 packaging for internal use -> 6 should-haves and Quick Share -> 7 could-haves. Details: `replica/architecture.md`, progress: `replica/features.csv`.
