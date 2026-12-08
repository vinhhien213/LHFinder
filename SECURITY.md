# Security

## Reporting a vulnerability
Please do not open a public issue for a security problem. Use GitHub's private vulnerability reporting on this repository (Security tab > Report a vulnerability) once the repository is public. Until then, contact the repository owner directly.

## Secrets policy
- No API keys, tokens, passwords, private keys, provisioning profiles or `Local.xcconfig` in the repository, issues, logs or commits.
- Local secrets live in an untracked `.env` (template: `.env.example`) or the macOS Keychain (app only). Worker secrets live in Cloudflare's secret store.
- `.gitignore` blocks the usual files; `make setup` enables a pre-commit hook that runs `scripts/check-secrets.sh`; CI runs the same scan on every push.
- If a secret is committed or pushed: revoke and rotate it first, then tell the owner. Removing the line from history alone is not enough.

## App security notes
- The main app is not sandboxed (it needs Accessibility, Apple Events and any-path file access); the Finder and Quick Look extensions are sandboxed and only read the selection.
- Requests from extensions (mailbox) and from the `lhfinder://` URL scheme are untrusted input and are validated.
- File operations never overwrite without a backup and can be undone.
- The app asks only for the permissions a feature needs and works with them denied.
