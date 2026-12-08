# LHFinder Quick Share Worker

Self-hosted: you deploy this Worker with your own Cloudflare account (Worker + R2 + D1). Single tenant, no user accounts, no personal data stored.

- Every `/v1` route needs `Authorization: Bearer <SHARE_SECRET>`. Public download pages are `/s/<token>` (the unguessable token is the access right).
- Files go through the Worker (`PUT /v1/shares/{id}/files/{n}`); R2 checks the declared sha256 while storing.
- Errors are `{"error":{"code","message"}}`. Contract: `docs/api-spec.md` section 2.

## Limits (all configurable as Worker vars; none are assumed to match your plan)
`MAX_FILE_BYTES` (default 104857600 = 100 MB, the Workers request body size on Free and Pro; raise it only if your plan allows), `MAX_FILES` (50), `MAX_EXPIRES_DAYS` (30; default expiry 7 days). No rate limiting in the Worker: add a Cloudflare rate-limiting rule if you need one.

## Deploy (not done by the repo; needs your Cloudflare login)
1. Create the D1 database and R2 bucket named in `wrangler.jsonc` (use the `cf` CLI; `cf cli search "create d1 database"`), put the database id into `wrangler.jsonc`.
2. Apply `schema.sql` to the D1 database.
3. Set the secret `SHARE_SECRET` (random, at least 16 characters; `openssl rand -base64 32`) as a Worker secret, never in a file.
4. Deploy, then enter the Worker URL and the secret in LHFinder > Kết nối > Quick Share.

## Test
`npm test` (Node 22+, uses `node:sqlite` and fakes for D1 and R2; no network).
