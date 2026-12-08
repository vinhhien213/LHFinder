// LHFinder Quick Share Worker. Single tenant, self-hosted: one bearer secret (env.SHARE_SECRET) guards every route
// except the public download pages (/s/<token>), where the unguessable token is the access right.
// Bindings: DB (D1, schema.sql), BUCKET (R2). Optional vars: MAX_FILE_BYTES, MAX_FILES, MAX_EXPIRES_DAYS.

const enc = new TextEncoder();
const DEFAULTS = { MAX_FILE_BYTES: 100 * 1024 * 1024, MAX_FILES: 50, MAX_EXPIRES_DAYS: 30, DEFAULT_EXPIRES_DAYS: 7 };

export class ApiError extends Error {
  constructor(status, code, message) { super(message); this.status = status; this.code = code; }
}

const json = (body, status = 200, extra = {}) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", "cache-control": "no-store", ...extra } });

const limit = (env, key) => Number(env[key]) > 0 ? Number(env[key]) : DEFAULTS[key];
const now = () => Math.floor(Date.now() / 1000);

function randomToken(bytes = 24) {
  const raw = crypto.getRandomValues(new Uint8Array(bytes));
  return btoa(String.fromCharCode(...raw)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** Constant-time comparison of two strings (hashes first so the length does not leak). */
export async function safeEqual(a, b) {
  const [x, y] = await Promise.all([crypto.subtle.digest("SHA-256", enc.encode(a)), crypto.subtle.digest("SHA-256", enc.encode(b))]);
  const ax = new Uint8Array(x), ay = new Uint8Array(y);
  let diff = 0;
  for (let i = 0; i < ax.length; i++) diff |= ax[i] ^ ay[i];
  return diff === 0;
}

async function requireAuth(request, env) {
  const secret = env.SHARE_SECRET;
  if (!secret || secret.length < 16) throw new ApiError(500, "not_configured", "SHARE_SECRET is missing or shorter than 16 characters.");
  const header = request.headers.get("authorization") ?? "";
  const given = header.startsWith("Bearer ") ? header.slice(7) : "";
  if (!(await safeEqual(given, secret))) throw new ApiError(401, "unauthorized", "Missing or wrong bearer secret.");
}

/** A file name safe to show and to put in a header: no path, no control characters, no quotes. */
export function cleanName(name) {
  const base = String(name ?? "").split(/[\\/]/).pop().replace(/[\u0000-\u001f\u007f"]/g, "").trim().slice(0, 200);
  if (!base || base === "." || base === "..") throw new ApiError(400, "bad_name", "Invalid file name.");
  return base;
}

export const escapeHtml = (s) => String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);

async function readJson(request) {
  try { return await request.json(); } catch { throw new ApiError(400, "bad_json", "Body must be JSON."); }
}

async function createShare(request, env) {
  const body = await readJson(request);
  const files = Array.isArray(body.files) ? body.files : [];
  if (files.length === 0 || files.length > limit(env, "MAX_FILES")) throw new ApiError(400, "bad_files", `Send 1 to ${limit(env, "MAX_FILES")} files.`);
  const days = body.expires_in === undefined ? DEFAULTS.DEFAULT_EXPIRES_DAYS * 86400 : Number(body.expires_in);
  if (!Number.isFinite(days) || days < 60 || days > limit(env, "MAX_EXPIRES_DAYS") * 86400) throw new ApiError(400, "bad_expiry", "expires_in is in seconds, at least 60 and within the allowed maximum.");
  const id = crypto.randomUUID(), token = randomToken();
  const objects = files.map((f, index) => {
    const size = Number(f.size);
    if (!Number.isInteger(size) || size < 0 || size > limit(env, "MAX_FILE_BYTES")) throw new ApiError(413, "too_large", `Each file must be at most ${limit(env, "MAX_FILE_BYTES")} bytes.`);
    if (!/^[0-9a-f]{64}$/.test(String(f.sha256 ?? ""))) throw new ApiError(400, "bad_sha256", "sha256 must be 64 lowercase hex characters.");
    return { id: crypto.randomUUID(), key: `${id}/${index}`, name: cleanName(f.name), size, sha256: f.sha256 };
  });
  const total = objects.reduce((n, o) => n + o.size, 0);
  const t = now();
  await env.DB.batch([
    env.DB.prepare("insert into shares (id, token, total_bytes, status, expires_at, created_at) values (?, ?, ?, 'pending', ?, ?)").bind(id, token, total, t + days, t),
    ...objects.map((o) => env.DB.prepare("insert into share_objects (id, share_id, r2_key, name, size, sha256) values (?, ?, ?, ?, ?, ?)").bind(o.id, id, o.key, o.name, o.size, o.sha256)),
  ]);
  return json({ share_id: id, expires_at: t + days, uploads: objects.map((o, index) => ({ index, path: `/v1/shares/${id}/files/${index}` })) }, 201);
}

async function loadShare(env, id) {
  const share = await env.DB.prepare("select * from shares where id = ?").bind(id).first();
  if (!share) throw new ApiError(404, "not_found", "No such share.");
  return share;
}

async function uploadFile(request, env, id, index) {
  const share = await loadShare(env, id);
  if (share.status !== "pending") throw new ApiError(409, "not_pending", "This share no longer accepts uploads.");
  const object = await env.DB.prepare("select * from share_objects where share_id = ? and r2_key = ?").bind(id, `${id}/${index}`).first();
  if (!object) throw new ApiError(404, "not_found", "No such file in this share.");
  if (Number(request.headers.get("content-length")) !== object.size) throw new ApiError(400, "size_mismatch", "Content-Length must equal the declared size.");
  // R2 verifies the checksum while storing and rejects the upload on a mismatch.
  try {
    await env.BUCKET.put(object.r2_key, request.body, { sha256: object.sha256 });
  } catch {
    await env.BUCKET.delete(object.r2_key);
    throw new ApiError(422, "checksum_mismatch", "The uploaded bytes do not match the declared sha256.");
  }
  return json({ ok: true });
}

async function completeShare(env, origin, id) {
  const share = await loadShare(env, id);
  if (share.status === "ready") return json({ url: `${origin}/s/${share.token}` });   // safe to repeat
  if (share.status !== "pending") throw new ApiError(409, "not_pending", "This share cannot be completed.");
  const { results } = await env.DB.prepare("select * from share_objects where share_id = ?").bind(id).all();
  for (const o of results) {
    const head = await env.BUCKET.head(o.r2_key);
    if (!head || head.size !== o.size) throw new ApiError(409, "incomplete", `File ${o.name} is not fully uploaded.`);
  }
  await env.DB.prepare("update shares set status = 'ready', completed_at = ? where id = ?").bind(now(), id).run();
  return json({ url: `${origin}/s/${share.token}` });
}

async function listShares(env) {
  const { results } = await env.DB.prepare("select id, status, total_bytes, expires_at, created_at from shares order by created_at desc limit 200").all();
  return json({ shares: results });
}

async function patchShare(request, env, id) {
  const share = await loadShare(env, id);
  const body = await readJson(request);
  if (body.revoke === true) {
    await deleteObjects(env, id);
    await env.DB.prepare("update shares set status = 'revoked' where id = ?").bind(id).run();
  } else if (body.expires_at !== undefined) {
    const at = Number(body.expires_at);
    if (!Number.isInteger(at) || at <= now() || at > now() + limit(env, "MAX_EXPIRES_DAYS") * 86400) throw new ApiError(400, "bad_expiry", "expires_at is out of range.");
    if (share.status !== "ready" && share.status !== "pending") throw new ApiError(409, "not_active", "This share is not active.");
    await env.DB.prepare("update shares set expires_at = ? where id = ?").bind(at, id).run();
  } else throw new ApiError(400, "bad_patch", "Send revoke: true or expires_at.");
  return json(await loadShare(env, id));
}

async function deleteObjects(env, id) {
  const { results } = await env.DB.prepare("select r2_key from share_objects where share_id = ?").bind(id).all();
  for (const o of results) await env.BUCKET.delete(o.r2_key);
}

async function activeShareByToken(env, token) {
  const share = await env.DB.prepare("select * from shares where token = ?").bind(token).first();
  if (!share || share.status !== "ready" || share.expires_at <= now()) throw new ApiError(404, "not_found", "This link is not available.");
  return share;
}

const pageHeaders = { "content-type": "text/html; charset=utf-8", "cache-control": "no-store", "x-content-type-options": "nosniff", "content-security-policy": "default-src 'none'; style-src 'unsafe-inline'", "referrer-policy": "no-referrer" };

async function downloadPage(env, token) {
  const share = await activeShareByToken(env, token);
  const { results } = await env.DB.prepare("select name, size, r2_key from share_objects where share_id = ?").bind(share.id).all();
  const rows = results.map((o) => `<li><a href="/s/${encodeURIComponent(token)}/${o.r2_key.split("/")[1]}">${escapeHtml(o.name)}</a> <small>${o.size} bytes</small></li>`).join("");
  return new Response(`<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Shared files</title><body style="font:16px -apple-system,sans-serif;margin:32px"><h2>Shared files</h2><ul>${rows}</ul><p><small>Expires ${new Date(share.expires_at * 1000).toUTCString()}</small></p>`, { headers: pageHeaders });
}

async function downloadFile(env, token, index) {
  const share = await activeShareByToken(env, token);
  const object = await env.DB.prepare("select * from share_objects where share_id = ? and r2_key = ?").bind(share.id, `${share.id}/${index}`).first();
  const body = object && (await env.BUCKET.get(object.r2_key));
  if (!body) throw new ApiError(404, "not_found", "This file is not available.");
  const ascii = object.name.replace(/[^\x20-\x7e]/g, "_");
  return new Response(body.body, { headers: {
    "content-type": "application/octet-stream", "content-length": String(object.size), "x-content-type-options": "nosniff",
    "content-disposition": `attachment; filename="${ascii}"; filename*=UTF-8''${encodeURIComponent(object.name)}`, "cache-control": "no-store",
  } });
}

/** Marks overdue shares as expired and deletes their files. Runs from the daily cron. */
export async function expireShares(env) {
  const { results } = await env.DB.prepare("select id from shares where status in ('pending','ready') and expires_at <= ?").bind(now()).all();
  for (const { id } of results) {
    await deleteObjects(env, id);
    await env.DB.prepare("update shares set status = 'expired' where id = ?").bind(id).run();
  }
  return results.length;
}

export async function handle(request, env) {
  try {
    const url = new URL(request.url);
    const parts = url.pathname.split("/").filter(Boolean);
    const method = request.method;
    if (parts[0] === "s") {
      if (method !== "GET") throw new ApiError(405, "method_not_allowed", "GET only.");
      if (parts.length === 2) return await downloadPage(env, parts[1]);
      if (parts.length === 3 && /^\d+$/.test(parts[2])) return await downloadFile(env, parts[1], parts[2]);
      throw new ApiError(404, "not_found", "Not found.");
    }
    if (parts[0] !== "v1" || parts[1] !== "shares") throw new ApiError(404, "not_found", "Not found.");
    await requireAuth(request, env);
    const id = parts[2];
    if (!id) {
      if (method === "POST") return await createShare(request, env);
      if (method === "GET") return await listShares(env);
    } else if (parts.length === 3 && method === "PATCH") return await patchShare(request, env, id);
    else if (parts.length === 4 && parts[3] === "complete" && method === "POST") return await completeShare(env, url.origin, id);
    else if (parts.length === 5 && parts[3] === "files" && /^\d+$/.test(parts[4]) && method === "PUT") return await uploadFile(request, env, id, parts[4]);
    throw new ApiError(404, "not_found", "Not found.");
  } catch (error) {
    if (error instanceof ApiError) return json({ error: { code: error.code, message: error.message } }, error.status);
    return json({ error: { code: "internal", message: "Unexpected error." } }, 500);
  }
}

export default { fetch: handle, scheduled: (_event, env, ctx) => ctx.waitUntil(expireShares(env)) };
