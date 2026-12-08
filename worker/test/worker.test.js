import test from "node:test";
import assert from "node:assert/strict";
import { DatabaseSync } from "node:sqlite";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { handle, expireShares, cleanName, safeEqual } from "../src/index.js";

// Minimal D1 stand-in on node:sqlite.
function fakeDB() {
  const db = new DatabaseSync(":memory:");
  db.exec(readFileSync(new URL("../schema.sql", import.meta.url), "utf8"));
  const stmt = (sql, args = []) => ({
    bind: (...a) => stmt(sql, a),
    first: async () => db.prepare(sql).get(...args) ?? null,
    all: async () => ({ results: db.prepare(sql).all(...args) }),
    run: async () => { db.prepare(sql).run(...args); },
  });
  return { prepare: (sql) => stmt(sql), batch: async (list) => { for (const s of list) await s.run(); }, raw: db };
}

function fakeBucket() {
  const map = new Map();
  return {
    map,
    put: async (key, body, opts) => {
      const data = Buffer.from(await new Response(body).arrayBuffer());
      if (opts?.sha256 && createHash("sha256").update(data).digest("hex") !== opts.sha256) throw new Error("bad digest");
      map.set(key, data);
    },
    head: async (key) => (map.has(key) ? { size: map.get(key).length } : null),
    get: async (key) => (map.has(key) ? { body: map.get(key) } : null),
    delete: async (key) => { map.delete(key); },
  };
}

const SECRET = createHash("sha256").update(String(Math.random())).digest("hex");   // random per run, never a real secret
const auth = { authorization: `Bearer ${SECRET}` };
const sha = (s) => createHash("sha256").update(s).digest("hex");
const env = () => ({ DB: fakeDB(), BUCKET: fakeBucket(), SHARE_SECRET: SECRET });
const call = (e, method, path, { body, headers = auth } = {}) =>
  handle(new Request("https://share.example" + path, { method, headers: { ...headers, ...(body && typeof body === "object" ? { "content-type": "application/json" } : {}) }, body: body && typeof body === "object" ? JSON.stringify(body) : body }), e);

async function shareWith(e, content = "hello", name = "a.txt") {
  const created = await (await call(e, "POST", "/v1/shares", { body: { files: [{ name, size: Buffer.byteLength(content), sha256: sha(content) }] } })).json();
  return created;
}

test("every API route needs the bearer secret, the public page does not", async () => {
  const e = env();
  assert.equal((await call(e, "GET", "/v1/shares", { headers: {} })).status, 401);
  assert.equal((await call(e, "GET", "/v1/shares", { headers: { authorization: "Bearer nope" } })).status, 401);
  assert.equal((await call(e, "GET", "/v1/shares")).status, 200);
  assert.equal((await call(e, "GET", "/s/unknown", { headers: {} })).status, 404);
});

test("a short or missing secret refuses everything", async () => {
  const e = { ...env(), SHARE_SECRET: "short" };
  assert.equal((await call(e, "GET", "/v1/shares", { headers: { authorization: "Bearer short" } })).status, 500);
});

test("full flow: create, upload, complete (repeatable), download, list", async () => {
  const e = env();
  const created = await shareWith(e);
  const up = await call(e, "PUT", created.uploads[0].path, { body: "hello", headers: { ...auth, "content-length": "5" } });
  assert.equal(up.status, 200);
  const done = await (await call(e, "POST", `/v1/shares/${created.share_id}/complete`)).json();
  const again = await (await call(e, "POST", `/v1/shares/${created.share_id}/complete`)).json();
  assert.equal(done.url, again.url);
  const token = new URL(done.url).pathname.split("/")[2];
  const page = await call(e, "GET", `/s/${token}`, { headers: {} });
  assert.match(await page.text(), /a\.txt/);
  const file = await call(e, "GET", `/s/${token}/0`, { headers: {} });
  assert.equal(await file.text(), "hello");
  assert.match(file.headers.get("content-disposition"), /^attachment;/);
  assert.equal(file.headers.get("x-content-type-options"), "nosniff");
  assert.equal((await (await call(e, "GET", "/v1/shares")).json()).shares.length, 1);
});

test("a wrong checksum or size is refused and nothing is kept", async () => {
  const e = env();
  const created = await shareWith(e);
  const bad = await call(e, "PUT", created.uploads[0].path, { body: "HELLO", headers: { ...auth, "content-length": "5" } });
  assert.equal(bad.status, 422);
  assert.equal(e.BUCKET.map.size, 0);
  assert.equal((await call(e, "PUT", created.uploads[0].path, { body: "hi", headers: { ...auth, "content-length": "2" } })).status, 400);
  assert.equal((await call(e, "POST", `/v1/shares/${created.share_id}/complete`)).status, 409);   // still incomplete
});

test("limits: file count, size, expiry, bad checksum text", async () => {
  const e = { ...env(), MAX_FILE_BYTES: "10", MAX_FILES: "1" };
  const file = { name: "a", size: 1, sha256: sha("x") };
  assert.equal((await call(e, "POST", "/v1/shares", { body: { files: [file, file] } })).status, 400);
  assert.equal((await call(e, "POST", "/v1/shares", { body: { files: [{ ...file, size: 11 }] } })).status, 413);
  assert.equal((await call(e, "POST", "/v1/shares", { body: { files: [{ ...file, sha256: "zz" }] } })).status, 400);
  assert.equal((await call(e, "POST", "/v1/shares", { body: { files: [file], expires_in: 10 } })).status, 400);
  assert.equal((await call(e, "POST", "/v1/shares", { body: { files: [file], expires_in: 999 * 86400 } })).status, 400);
  assert.equal((await call(e, "POST", "/v1/shares", { body: "not json", headers: auth })).status, 400);
});

test("file names are cleaned and escaped on the page", async () => {
  assert.equal(cleanName("../../etc/pass\"wd"), "passwd");
  assert.throws(() => cleanName(".."));
  const e = env();
  const created = await shareWith(e, "x", "<img src=x onerror=alert(1)>.txt");
  await call(e, "PUT", created.uploads[0].path, { body: "x", headers: { ...auth, "content-length": "1" } });
  const done = await (await call(e, "POST", `/v1/shares/${created.share_id}/complete`)).json();
  const html = await (await call(e, "GET", new URL(done.url).pathname, { headers: {} })).text();
  assert.ok(!html.includes("<img"));
  assert.ok(html.includes("&lt;img"));
});

test("revoke deletes the files and the link stops working; expiry job does the same", async () => {
  const e = env();
  const created = await shareWith(e);
  await call(e, "PUT", created.uploads[0].path, { body: "hello", headers: { ...auth, "content-length": "5" } });
  const done = await (await call(e, "POST", `/v1/shares/${created.share_id}/complete`)).json();
  const path = new URL(done.url).pathname;
  assert.equal((await call(e, "GET", path, { headers: {} })).status, 200);
  await call(e, "PATCH", `/v1/shares/${created.share_id}`, { body: { revoke: true } });
  assert.equal(e.BUCKET.map.size, 0);
  assert.equal((await call(e, "GET", path, { headers: {} })).status, 404);

  const second = await shareWith(e);
  await call(e, "PUT", second.uploads[0].path, { body: "hello", headers: { ...auth, "content-length": "5" } });
  const d2 = await (await call(e, "POST", `/v1/shares/${second.share_id}/complete`)).json();
  e.DB.raw.exec(`update shares set expires_at = 1 where id = '${second.share_id}'`);
  assert.equal((await call(e, "GET", new URL(d2.url).pathname, { headers: {} })).status, 404);   // expired at read time
  assert.equal(await expireShares(e), 1);
  assert.equal(e.BUCKET.map.size, 0);
});

test("safeEqual", async () => {
  assert.ok(await safeEqual("abc", "abc"));
  assert.ok(!(await safeEqual("abc", "abd")));
});
