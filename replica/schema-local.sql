-- FinderLab local store: SQLite file in the App Group container. One user per Mac.
-- Times are integer epoch seconds (UTC). Secrets never go here (Keychain only).
-- Written by the app only; extensions open it read-only.
pragma foreign_keys = on;

create table operation_history (          -- rename, move, copy, overwrite: powers undo and "History"
  id integer primary key,
  kind text not null check (kind in ('rename','move','copy','overwrite','delete_to_trash','sync')),
  batch_id text not null,                  -- groups one user action
  src_path text not null,
  dst_path text,
  backup_path text,                        -- Trash location for overwrite
  status text not null default 'done' check (status in ('done','undone','failed')),
  error text,
  created_at integer not null default (unixepoch()),
  updated_at integer not null default (unixepoch())
);
create index operation_history_batch on operation_history (batch_id);
create index operation_history_created on operation_history (created_at desc);

create table favorite_folders (           -- Copy To / Move To
  id integer primary key,
  path text not null unique,
  bookmark blob,                           -- security-scoped bookmark for sandboxed readers
  sort_order integer not null default 0,
  created_at integer not null default (unixepoch())
);

create table recent_folders (
  id integer primary key,
  path text not null unique,
  last_used_at integer not null default (unixepoch())
);
create index recent_folders_used on recent_folders (last_used_at desc);

create table sync_jobs (                  -- Folder Sync
  id integer primary key,
  name text not null,
  folder_a text not null,
  folder_b text not null,
  mode text not null default 'two_way' check (mode in ('two_way','a_to_b','b_to_a')),
  interval_minutes integer check (interval_minutes is null or interval_minutes >= 1),
  enabled integer not null default 1 check (enabled in (0,1)),
  last_run_at integer,
  last_status text check (last_status in ('ok','error','skipped')),
  created_at integer not null default (unixepoch())
);

create table indexed_files (              -- Find files / AI Search (built on demand)
  id integer primary key,
  path text not null unique,
  name text not null,
  size integer not null,
  modified_at integer not null,
  content_indexed integer not null default 0 check (content_indexed in (0,1)),
  indexed_at integer not null default (unixepoch())
);
create index indexed_files_name on indexed_files (name);
create index indexed_files_modified on indexed_files (modified_at desc);
create virtual table indexed_files_fts using fts5 (name, content, tokenize = 'unicode61 remove_diacritics 2');
-- remove_diacritics folds accents (verified: 'hoa' matches 'Hóa') but NOT the letter đ/Đ (verified: 'don' does not match 'đơn').
-- So the app must replace đ->d and Đ->D in BOTH the indexed text and the query before touching this table.
-- Rows share rowid with indexed_files.id; the original name stays in indexed_files.name.

create table snippet_groups (
  id integer primary key,
  name text not null,
  sort_order integer not null default 0,
  created_at integer not null default (unixepoch())
);

create table snippets (                   -- text or image snippets
  id integer primary key,
  group_id integer not null references snippet_groups(id) on delete cascade,
  title text not null,
  kind text not null default 'text' check (kind in ('text','image')),
  body text,                               -- text snippets
  image_path text,                         -- image snippets, file in the App Group container
  created_at integer not null default (unixepoch()),
  updated_at integer not null default (unixepoch()),
  check ((kind = 'text' and body is not null) or (kind = 'image' and image_path is not null))
);
create index snippets_group on snippets (group_id);

create table notes (
  id integer primary key,
  body text not null default '',
  color text not null default 'yellow',
  pinned integer not null default 0 check (pinned in (0,1)),
  created_at integer not null default (unixepoch()),
  updated_at integer not null default (unixepoch())
);

create table clipboard_items (            -- Clipboard History. Sensitive items (e.g. Wi-Fi passwords) are never inserted.
  id integer primary key,
  kind text not null check (kind in ('text','image','file')),
  text_value text,
  blob_path text,
  source_app text,
  pinned integer not null default 0 check (pinned in (0,1)),
  created_at integer not null default (unixepoch())
);
create index clipboard_items_created on clipboard_items (created_at desc);

create table remote_connections (         -- Upload To: SFTP / FTP / SMB. Password or key lives in Keychain under keychain_ref.
  id integer primary key,
  name text not null,
  protocol text not null check (protocol in ('sftp','ftp','smb')),
  host text not null,
  port integer check (port is null or port between 1 and 65535),
  username text,
  remote_path text not null default '/',
  keychain_ref text,
  created_at integer not null default (unixepoch())
);

create table upload_jobs (                -- Quick Share and Upload To progress, resumable
  id integer primary key,
  target text not null check (target in ('quick_share','gdrive','onedrive','remote')),
  remote_connection_id integer references remote_connections(id) on delete set null,
  share_id text,                           -- server share id for quick_share
  source_paths text not null,              -- JSON array
  status text not null default 'queued' check (status in ('queued','preparing','uploading','done','failed','cancelled')),
  bytes_total integer not null default 0,
  bytes_sent integer not null default 0,
  result_url text,
  error text,
  created_at integer not null default (unixepoch()),
  updated_at integer not null default (unixepoch())
);
create index upload_jobs_status on upload_jobs (status);

create table cull_decisions (             -- Cull Photo: never touches the originals
  id integer primary key,
  path text not null unique,
  decision text not null default 'none' check (decision in ('none','pick','reject')),
  rating integer not null default 0 check (rating between 0 and 5),
  updated_at integer not null default (unixepoch())
);
