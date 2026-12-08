# Handoff: connections (bring your own account)

Done: Connections module (profiles, Keychain, curl upload, SMB URL), Kết nối screen, deep link `connections`, project.yml dependency, docs/connections-contract.md. 325 tests, make build OK.
Not verified: no real SFTP/FTP/SMB server was used; curl config parsing was checked against a closed port only. Keychain code is not unit tested (memory store used).
Blocked for the owner: Drive/OneDrive OAuth client ids, Quick Share Worker API confirmation.

## Addendum: Quick Share
Built: `worker/` (Worker, schema, wrangler.jsonc with a placeholder database id, README, 8 node tests), `QuickShareClient` (3 tests with a stub URLSession), Quick Share box in the Kết nối screen. Contract in docs/api-spec.md section 2.
Not done: deploy (needs a Cloudflare login and a real D1 id), real round trip, ZIP download of a whole share, Worker rate limiting.
