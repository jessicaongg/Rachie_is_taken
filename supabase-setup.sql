-- Wedding 101 database. Run once in Supabase: SQL Editor -> New query -> paste all -> Run.
-- Who can do what (enforced by the database, not just the app):
--   owner   (the bride, plus any co-planner she approves): the whole plan.
--   party   (bridesmaids, groomsmen): only the wedding-party page the owner chooses to share, plus announcements.
--   pending (joined with the invite link, not approved yet): nothing.
-- The only thing to edit below is the bride's email at the very bottom.

create table if not exists members (
  email text primary key,
  role  text not null default 'pending'
);
alter table members add column if not exists name text;
alter table members add column if not exists phone text;
alter table members add column if not exists size text;
alter table members add column if not exists joined_at timestamptz not null default now();
alter table members drop constraint if exists members_role_check;
alter table members add constraint members_role_check check (role in ('owner', 'party', 'pending'));
create table if not exists settings (id text primary key, invite_code text not null);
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
alter table settings enable row level security;

create or replace function my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from members where lower(email) = lower(auth.jwt() ->> 'email') and role <> 'pending'
$$;

-- Called by the app when someone opens the invite link: adds them as 'pending' if the code is right.
create or replace function join_wedding(code text, nm text, ph text, sz text) returns text
language plpgsql security definer set search_path = public as $$
declare em text := lower(auth.jwt() ->> 'email');
begin
  if em is null then raise exception 'not signed in'; end if;
  if not exists (select 1 from settings where id = 'main' and invite_code = code) then
    raise exception 'wrong invite code';
  end if;
  insert into members (email, role, name, phone, size)
  values (em, 'pending', left(nm, 80), left(ph, 40), left(sz, 40))
  on conflict (email) do update set name = excluded.name, phone = excluded.phone, size = excluded.size
    where members.role = 'pending';
  return 'pending';
end $$;
revoke all on function join_wedding(text, text, text, text) from public, anon;
grant execute on function join_wedding(text, text, text, text) to authenticated;

drop policy if exists "see own membership" on members;
create policy "see own membership" on members for select to authenticated
  using (lower(email) = lower(auth.jwt() ->> 'email') or my_role() = 'owner');
-- The bride approves, changes or removes people.
drop policy if exists "owner changes members" on members;
drop policy if exists "owner removes members" on members;
create policy "owner changes members" on members for update to authenticated using (my_role() = 'owner') with check (my_role() = 'owner');
create policy "owner removes members" on members for delete to authenticated using (my_role() = 'owner');

-- The invite code: only owners can see or change it.
drop policy if exists "owner reads settings" on settings;
drop policy if exists "owner adds settings" on settings;
drop policy if exists "owner changes settings" on settings;
create policy "owner reads settings"   on settings for select to authenticated using (my_role() = 'owner');
create policy "owner adds settings"    on settings for insert to authenticated with check (my_role() = 'owner');
create policy "owner changes settings" on settings for update to authenticated using (my_role() = 'owner') with check (my_role() = 'owner');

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

-- The bride. Put her real email here (lower case). Everyone else joins with the invite link in the app.
insert into members (email, role, name) values
  ('bride@example.com', 'owner', 'Bride')
on conflict (email) do update set role = 'owner';
