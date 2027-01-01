-- The plan somebody shares with a crew. One per person, a new one takes the place of the old one.
create table plan (
  member_id uuid primary key references member on delete cascade,
  content jsonb not null,
  trainings smallint not null,
  updated_at timestamptz not null default now()
);
