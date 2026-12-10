-- Wedding 101 database. Run once in Supabase: SQL Editor -> New query -> paste all -> Run.
-- Who can do what (enforced by the database, not just the app):
--   owner   (the bride only): everything, including the gatecrash plan, and who can sign in.
--   planner (a co-planner, e.g. the groom): the whole plan, but never the gatecrash plan or the member list.
--   party   (bridesmaids, groomsmen): only the wedding-party page the bride chooses to share, plus announcements.
--           Bridesmaids (bride's side) see to-dos for everyone and for the bride's side; groomsmen only everyone's and the groom's side.
--           Members on the bride's side also see and edit the gatecrash plan, but only while the bride has switched it on.
--           Each side can add its own team to-dos; the couple see them too.
--           Members on the bride's side also share a private hen's night space that the bride herself can never read.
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
alter table members add column if not exists side text not null default '';
alter table members drop constraint if exists members_side_check;
alter table members add constraint members_side_check check (side in ('', 'bride', 'groom'));
alter table members drop constraint if exists members_role_check;
alter table members add constraint members_role_check check (role in ('owner', 'planner', 'party', 'pending'));
create table if not exists settings (id text primary key, invite_code text not null);
create table if not exists plan   (id text primary key, data jsonb not null, updated_at timestamptz not null default now());
create table if not exists shared (id text primary key, data jsonb not null, updated_at timestamptz not null default now());
create table if not exists bridal (id text primary key, data jsonb not null, visible boolean not null default false, updated_at timestamptz not null default now());
create table if not exists ticks (task_id text primary key, scope text not null default 'all', done boolean not null default false, by_name text, at timestamptz not null default now());
create table if not exists hens (
  id bigint generated always as identity primary key,
  kind text not null check (kind in ('date', 'idea', 'todo', 'cost', 'msg', 'vote')),
  data jsonb not null default '{}' check (pg_column_size(data) < 8000),
  ref bigint references hens(id) on delete cascade,
  who text not null default '' check (length(who) <= 80),
  author text not null default lower(auth.jwt() ->> 'email'),
  created_at timestamptz not null default now()
);
create unique index if not exists hens_one_vote on hens (ref, author) where kind = 'vote';
create table if not exists sidetodo (
  id bigint generated always as identity primary key,
  side text not null check (side in ('bride', 'groom')),
  t text not null check (length(t) between 1 and 300),
  who text not null default '' check (length(who) <= 80),
  due date,
  link text not null default '' check (length(link) <= 500),
  done boolean not null default false,
  by_name text not null default '' check (length(by_name) <= 80),
  author text not null default lower(auth.jwt() ->> 'email'),
  created_at timestamptz not null default now()
);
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
alter table bridal  enable row level security;
alter table ticks   enable row level security;
alter table hens    enable row level security;
alter table sidetodo enable row level security;

create or replace function my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from members where lower(email) = lower(auth.jwt() ->> 'email') and role <> 'pending'
$$;

create or replace function my_side() returns text
language sql stable security definer set search_path = public as $$
  select side from members where lower(email) = lower(auth.jwt() ->> 'email') and role <> 'pending'
$$;

-- Called by the app when someone ticks a wedding-party to-do. Only tasks that are really on their page can be ticked.
create or replace function tick_task(tid text, d boolean, nm text) returns void
language plpgsql security definer set search_path = public as $$
declare r text := my_role(); sc text;
begin
  if r is null then raise exception 'not allowed'; end if;
  -- To-dos live in three rows: 'main' (everyone), 'bride' and 'groom'. You can only tick one on a row you can read.
  select case when shared.id = 'main' then 'all' else shared.id end into sc
    from shared, jsonb_array_elements(coalesce(data->'ptasks', '[]')) t
   where t->>'id' = tid and (shared.id = 'main' or r in ('owner', 'planner') or shared.id = my_side())
   limit 1;
  if sc is not null then null;
  elsif (r = 'owner' or my_side() = 'bride')
    and exists (select 1 from bridal, jsonb_array_elements(coalesce(data->'prep', '[]') || coalesce(data->'games', '[]')) t
                where bridal.id = 'main' and (bridal.visible or r = 'owner') and t->>'id' = tid) then sc := 'gc';
  else raise exception 'no such task'; end if;
  insert into ticks (task_id, scope, done, by_name, at) values (tid, sc, d, left(nm, 80), now())
  on conflict (task_id) do update set done = excluded.done, by_name = excluded.by_name, at = now(), scope = excluded.scope;
end $$;
revoke all on function tick_task(text, boolean, text) from public, anon;
grant execute on function tick_task(text, boolean, text) to authenticated;

-- Bridesmaids edit the gatecrash plan with the bride, but only while she has it switched on. Only she can switch it on or off.
create or replace function save_gatecrash(d jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if pg_column_size(d) > 200000 then raise exception 'too big'; end if;
  if my_role() = 'owner'
     or (my_role() = 'party' and my_side() = 'bride' and exists (select 1 from bridal where id = 'main' and visible)) then
    update bridal set data = d, updated_at = now() where id = 'main';
  else raise exception 'not allowed'; end if;
end $$;
revoke all on function save_gatecrash(jsonb) from public, anon;
grant execute on function save_gatecrash(jsonb) to authenticated;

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
-- The bride approves, invites by email, changes or removes people.
drop policy if exists "owner changes members" on members;
drop policy if exists "owner removes members" on members;
drop policy if exists "owner adds members" on members;
create policy "owner adds members" on members for insert to authenticated with check (my_role() = 'owner');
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
create policy "owner reads plan"   on plan for select to authenticated using (my_role() in ('owner', 'planner'));
create policy "owner adds plan"    on plan for insert to authenticated with check (my_role() in ('owner', 'planner'));
create policy "owner changes plan" on plan for update to authenticated using (my_role() in ('owner', 'planner')) with check (my_role() in ('owner', 'planner'));

-- The wedding-party page: everyone on the list reads it, only owners write it.
drop policy if exists "members read shared" on shared;
drop policy if exists "owner adds shared"   on shared;
drop policy if exists "owner changes shared" on shared;
create policy "members read shared"  on shared for select to authenticated
  using (my_role() in ('owner', 'planner') or (my_role() = 'party' and (id = 'main' or id = my_side())));
create policy "owner adds shared"    on shared for insert to authenticated with check (my_role() in ('owner', 'planner'));
create policy "owner changes shared" on shared for update to authenticated using (my_role() in ('owner', 'planner')) with check (my_role() in ('owner', 'planner'));

-- The gatecrash plan: only the bride writes it. The bride's side reads it only while she has it switched on.
-- Co-planners (the groom) and the groom's side can never read it.
drop policy if exists "bride side reads bridal" on bridal;
drop policy if exists "bride adds bridal"       on bridal;
drop policy if exists "bride changes bridal"    on bridal;
create policy "bride side reads bridal" on bridal for select to authenticated
  using (my_role() = 'owner' or (my_role() = 'party' and my_side() = 'bride' and visible));
create policy "bride adds bridal"    on bridal for insert to authenticated with check (my_role() = 'owner');
create policy "bride changes bridal" on bridal for update to authenticated using (my_role() = 'owner') with check (my_role() = 'owner');

-- To-do ticks: you see ticks for the to-dos you can see. Gatecrash ticks ('gc'): the bride and her side only. Written only through tick_task().
drop policy if exists "members read ticks" on ticks;
create policy "members read ticks" on ticks for select to authenticated
  using (scope = 'all' and my_role() is not null
      or scope in ('bride', 'groom') and (my_role() in ('owner', 'planner') or (my_role() = 'party' and my_side() = scope))
      or scope = 'gc' and (my_role() = 'owner' or (my_role() = 'party' and my_side() = 'bride')));

-- Team to-dos the wedding party add themselves: each side sees, adds, ticks and deletes its own; the couple see all.
drop policy if exists "side todo read"   on sidetodo;
drop policy if exists "side todo add"    on sidetodo;
drop policy if exists "side todo change" on sidetodo;
drop policy if exists "side todo remove" on sidetodo;
create policy "side todo read"   on sidetodo for select to authenticated
  using (my_role() in ('owner', 'planner') or (my_role() = 'party' and side = my_side()));
create policy "side todo add"    on sidetodo for insert to authenticated
  with check ((my_role() in ('owner', 'planner') or (my_role() = 'party' and side = my_side())) and author = lower(auth.jwt() ->> 'email'));
create policy "side todo change" on sidetodo for update to authenticated
  using (my_role() in ('owner', 'planner') or (my_role() = 'party' and side = my_side()))
  with check (my_role() in ('owner', 'planner') or (my_role() = 'party' and side = my_side()));
create policy "side todo remove" on sidetodo for delete to authenticated
  using (my_role() in ('owner', 'planner') or (my_role() = 'party' and side = my_side()));

-- Hen's night: only the bride's side of the wedding party. The bride (owner) and co-planners are not let in.
create or replace function hens_ok() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(my_role() = 'party' and my_side() = 'bride', false)
$$;
drop policy if exists "hens read"   on hens;
drop policy if exists "hens add"    on hens;
drop policy if exists "hens change" on hens;
drop policy if exists "hens remove" on hens;
create policy "hens read"   on hens for select to authenticated using (hens_ok());
create policy "hens add"    on hens for insert to authenticated with check (hens_ok() and author = lower(auth.jwt() ->> 'email'));
create policy "hens change" on hens for update to authenticated using (hens_ok() and kind not in ('vote', 'msg')) with check (hens_ok() and kind not in ('vote', 'msg'));
create policy "hens remove" on hens for delete to authenticated using (hens_ok() and (kind not in ('vote', 'msg') or author = lower(auth.jwt() ->> 'email')));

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
