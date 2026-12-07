-- AUREL schema. The backend owns this database; no browser or mobile client
-- talks to Postgres directly.
create table if not exists aurel_users (
  id text primary key,
  display_name text not null default 'AUREL listener',
  email text,
  auth_provider text not null default 'device',
  plan text not null default 'free',
  plan_expires_at timestamptz,
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

alter table aurel_users add column if not exists email text;
alter table aurel_users add column if not exists auth_provider text not null default 'device';
alter table aurel_users add column if not exists plan text not null default 'free';
alter table aurel_users add column if not exists plan_expires_at timestamptz;

create table if not exists aurel_voice_sessions (
  id text primary key,
  user_id text not null references aurel_users(id) on delete cascade,
  room_name text not null unique,
  status text not null default 'active',
  started_at timestamptz not null default now(),
  ended_at timestamptz,
  duration_seconds integer not null default 0
);
create index if not exists aurel_voice_sessions_user_idx
  on aurel_voice_sessions(user_id, started_at desc);

create table if not exists aurel_usage_events (
  id bigserial primary key,
  user_id text not null references aurel_users(id) on delete cascade,
  event_type text not null,
  quantity numeric(12, 3) not null default 0,
  unit text not null,
  cost_inr numeric(12, 4) not null default 0,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index if not exists aurel_usage_events_user_idx
  on aurel_usage_events(user_id, created_at desc);
create index if not exists aurel_usage_events_type_idx
  on aurel_usage_events(event_type, created_at desc);

create table if not exists aurel_translation_sessions (
  id text primary key,
  code text not null unique,
  mode text not null default 'solo',
  status text not null default 'waiting',
  room_name text not null unique,
  creator_user_id text not null references aurel_users(id) on delete cascade,
  creator_language text not null,
  peer_language text not null,
  joiner_user_id text references aurel_users(id) on delete set null,
  joiner_language text,
  join_attempts integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  expires_at timestamptz not null,
  ended_at timestamptz
);
alter table aurel_translation_sessions
  add column if not exists join_attempts integer not null default 0;
alter table aurel_translation_sessions
  add column if not exists updated_at timestamptz not null default now();
create index if not exists aurel_translation_sessions_code_idx
  on aurel_translation_sessions(code);
create index if not exists aurel_translation_sessions_user_idx
  on aurel_translation_sessions(creator_user_id, created_at desc);

create table if not exists aurel_purchases (
  id text primary key,
  user_id text not null references aurel_users(id) on delete cascade,
  platform text not null default 'google_play',
  product_id text not null,
  purchase_token text not null unique,
  status text not null default 'active',
  expires_at timestamptz,
  raw jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists aurel_purchases_user_idx
  on aurel_purchases(user_id, created_at desc);

create table if not exists aurel_memories (
  id text primary key,
  user_id text not null references aurel_users(id) on delete cascade,
  content text not null,
  category text not null default 'note',
  source text not null default 'manual',
  embedding jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists aurel_memories_user_idx
  on aurel_memories(user_id, updated_at desc);

create table if not exists aurel_notes (
  id text primary key,
  user_id text not null references aurel_users(id) on delete cascade,
  title text not null default 'Untitled note',
  transcript text not null default '',
  duration_seconds integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists aurel_notes_user_idx
  on aurel_notes(user_id, created_at desc);

create table if not exists aurel_conversations (
  id text primary key,
  user_id text not null references aurel_users(id) on delete cascade,
  title text not null default 'New conversation',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists aurel_messages (
  id text primary key,
  conversation_id text not null references aurel_conversations(id) on delete cascade,
  role text not null,
  content text not null,
  created_at timestamptz not null default now()
);
create index if not exists aurel_messages_conversation_idx
  on aurel_messages(conversation_id, created_at);
