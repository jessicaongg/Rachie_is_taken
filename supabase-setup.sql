-- Wedding 101 database. Run once in Supabase: SQL Editor -> New query -> paste all -> Run.
-- Who can do what (enforced by the database, not just the app):
--   owner (the bride, plus any co-planner she trusts): the whole plan.
--   party (bridesmaids, groomsmen): only the wedding-party page the owner chooses to share, plus announcements.

create table if not exists members (
  email text primary key,
  role  text not null default 'party' check (role in ('owner', 'party'))
);
create table if not exists plan   (id text primary key, data jsonb not null, updated_at timestamptz not null default now());
create table if not exists shared (id text primary key, data jsonb not null, updated_at timestamptz not null default now());
create table if not exists posts (
  id bigint generated always as identity primary key,
  who text not null check (length(who) between 1 and 80),
  body text not null check (length(body) between 1 and 4000),
  author text not null default lower(auth.jwt() ->> 'email'),
  created_at timestamptz not null default now()
);

alter table members enable row level security;
alter table plan    enable row level security;
alter table shared  enable row level security;
alter table posts   enable row level security;

create or replace function my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from members where lower(email) = lower(auth.jwt() ->> 'email')
$$;

drop policy if exists "see own membership" on members;
create policy "see own membership" on members for select to authenticated
  using (lower(email) = lower(auth.jwt() ->> 'email'));

-- The full plan: owners only.
drop policy if exists "owner reads plan"   on plan;
drop policy if exists "owner adds plan"    on plan;
drop policy if exists "owner changes plan" on plan;
create policy "owner reads plan"   on plan for select to authenticated using (my_role() = 'owner');
create policy "owner adds plan"    on plan for insert to authenticated with check (my_role() = 'owner');
create policy "owner changes plan" on plan for update to authenticated using (my_role() = 'owner') with check (my_role() = 'owner');

-- The wedding-party page: everyone on the list reads it, only owners write it.
drop policy if exists "members read shared" on shared;
drop policy if exists "owner adds shared"   on shared;
drop policy if exists "owner changes shared" on shared;
create policy "members read shared"  on shared for select to authenticated using (my_role() is not null);
create policy "owner adds shared"    on shared for insert to authenticated with check (my_role() = 'owner');
create policy "owner changes shared" on shared for update to authenticated using (my_role() = 'owner') with check (my_role() = 'owner');

-- Announcements: everyone on the list reads and posts; you can delete your own, owners can delete any.
drop policy if exists "members read posts"  on posts;
drop policy if exists "members add posts"   on posts;
drop policy if exists "delete own or owner" on posts;
create policy "members read posts" on posts for select to authenticated using (my_role() is not null);
create policy "members add posts"  on posts for insert to authenticated
  with check (my_role() is not null and author = lower(auth.jwt() ->> 'email'));
create policy "delete own or owner" on posts for delete to authenticated
  using (my_role() = 'owner' or author = lower(auth.jwt() ->> 'email'));

-- Who's on the list. Replace with real emails; add more lines any time.
insert into members (email, role) values
  ('bride@example.com',      'owner'),
  ('bridesmaid1@example.com', 'party')
on conflict (email) do update set role = excluded.role;
