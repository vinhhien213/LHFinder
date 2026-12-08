# Connections contract (bring-your-own-account)

Owner decision (2026-12-09): customers sign in with their own accounts; the app only provides the connection.

## Built
- SFTP, FTP, FTPS upload through the system `curl`; SMB opens `smb://user@host/share` and macOS mounts it (then Copy To works).
- Profiles in `Application Support/LHFinder/connections.json` (no secrets); passwords in the Keychain (service `com.lhfinder.connections`, this device only).
- Password goes to curl through stdin config, never in arguments. FTPS refuses plain-text fallback. Uploads never overwrite (`name 2.ext`).
- Limits: SFTP fails closed on an unknown host key (curl checks `~/.ssh/known_hosts`), so the host must be known to ssh first; plain FTP is unencrypted by nature.

## Not built (need something only the owner can supply)
- Google Drive and OneDrive: OAuth sign-in in the system browser (PKCE, no client secret) with the customer's own account. Needs an OAuth client id registered by the owner (Google Cloud and Microsoft Entra). Not invented; the feature stays off until set.
- Quick Share: the customer's own Cloudflare Worker + R2 (self-hosted, decision 6). Needs the owner to confirm the Worker API in docs/api-spec.md before any server code.
