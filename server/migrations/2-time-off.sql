-- Somebody is on a break this week, so nobody waits for their plates. Nothing says why or until when.
alter table week add column away boolean not null default false;
