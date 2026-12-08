-- LHFinder Quick Share store: Cloudflare D1 (SQLite), self-hosted per user. Single tenant.
-- Times are integer epoch seconds (UTC).
-- Access rule: every Worker route checks one bearer secret before touching these tables (D1 has no RLS).
-- No personal data is stored.
pragma foreign_keys = on;

create table shares (
  id text primary key,                     -- uuid generated in the Worker
  token text not null unique,              -- random, appears in the public URL
  total_bytes integer not null default 0 check (total_bytes >= 0),
  status text not null default 'pending' check (status in ('pending','ready','revoked','expired')),
  expires_at integer not null,
  completed_at integer,
  created_at integer not null default (unixepoch())
);
create index shares_expiry on shares (status, expires_at);

create table share_objects (
  id text primary key,
  share_id text not null references shares(id) on delete cascade,
  r2_key text not null unique,
  name text not null,
  size integer not null check (size >= 0),
  sha256 text not null
);
create index share_objects_share on share_objects (share_id);
