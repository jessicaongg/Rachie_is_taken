-- Run once in Supabase: SQL Editor -> New query -> paste -> Run.
-- Then add each person's email below, and create their login under Authentication -> Users.
create table if not exists members (email text primary key);
create table if not exists plan (
  id text primary key,
  data jsonb not null,
  updated_at timestamptz not null default now()
);
alter table members enable row level security;
alter table plan enable row level security;

create or replace function is_member() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from members where lower(email) = lower(auth.jwt() ->> 'email'))
$$;

drop policy if exists "see own membership" on members;
create policy "see own membership" on members for select to authenticated
  using (lower(email) = lower(auth.jwt() ->> 'email'));
drop policy if exists "members read plan" on plan;
create policy "members read plan" on plan for select to authenticated using (is_member());
drop policy if exists "members add plan" on plan;
create policy "members add plan" on plan for insert to authenticated with check (is_member());
drop policy if exists "members change plan" on plan;
create policy "members change plan" on plan for update to authenticated using (is_member()) with check (is_member());

-- Replace with real emails:
insert into members (email) values ('you@example.com'), ('bride@example.com')
on conflict do nothing;
