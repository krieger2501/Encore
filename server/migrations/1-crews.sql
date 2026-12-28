-- A person is only a random token on one iPhone. There is no mail address and no name here.
create table person (
  id uuid primary key default gen_random_uuid(),
  token_hash bytea not null unique,
  created_at timestamptz not null default now(),
  seen_on date not null default current_date
);

create table crew (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  -- With both off, a crew only shows who trained.
  has_duel boolean not null,
  has_goal boolean not null,
  code text unique,
  code_expires_at timestamptz,
  created_at timestamptz not null default now()
);

-- The name and what is shared belong to the membership, so every crew can know somebody differently.
create table member (
  id uuid primary key default gen_random_uuid(),
  crew_id uuid not null references crew on delete cascade,
  person_id uuid not null references person on delete cascade,
  name text not null,
  is_owner boolean not null default false,
  shares_plates boolean not null,
  shares_weight boolean not null,
  shares_medals boolean not null,
  shares_days boolean not null,
  joined_at timestamptz not null default now(),
  unique (crew_id, person_id)
);
create index on member (person_id);

-- What is not shared is null, so nobody can read it by accident.
create table week (
  member_id uuid not null references member on delete cascade,
  monday date not null,
  plates smallint,
  -- One bit per day, Monday is 1.
  days smallint,
  primary key (member_id, monday)
);

create table month (
  member_id uuid not null references member on delete cascade,
  first date not null,
  kilograms integer not null,
  primary key (member_id, first)
);

create table event (
  id uuid primary key default gen_random_uuid(),
  crew_id uuid not null references crew on delete cascade,
  member_id uuid not null references member on delete cascade,
  kind text not null,
  -- Sending the same thing twice does not show it twice.
  key text not null,
  subject text,
  value integer,
  created_at timestamptz not null default now(),
  unique (member_id, key)
);
create index on event (crew_id, created_at desc);

create table cheer (
  event_id uuid not null references event on delete cascade,
  member_id uuid not null references member on delete cascade,
  primary key (event_id, member_id)
);

create table gym (
  id uuid not null,
  crew_id uuid not null references crew on delete cascade,
  member_id uuid not null references member on delete cascade,
  name text not null,
  content jsonb not null,
  machine_count integer not null,
  updated_at timestamptz not null default now(),
  primary key (crew_id, id)
);
