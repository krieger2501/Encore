-- Who wants to hear from a crew, and where. An address of an iPhone is only there as long as one crew may use it.
alter table member add column wants_notices boolean not null default false;
-- At most one reminder per week, whatever happens to the server on that day.
alter table person add column reminded_week date;
create table device (
  token text primary key,
  person_id uuid not null references person on delete cascade,
  -- Apps from Xcode have their addresses on another server of Apple.
  is_sandbox boolean not null default false,
  added_at timestamptz not null default now()
);
create index on device (person_id);
