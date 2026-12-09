-- Project 365: run once in a NEW Supabase project, as the database owner.
-- No credentials in this file. After running it, create the two Auth users and map their UUIDs.
begin;
create schema project365_private;
revoke all on schema project365_private from public;
grant usage on schema project365_private to authenticated;
create table public.competition (
  id integer primary key check (id = 1),
  start_date date not null
);
insert into public.competition values (1, '2026-12-14');
create table public.profiles (
  player text primary key check (player in ('Luke','Ben')),
  avatar text not null default '' check (length(avatar) <= 150000 and (avatar = '' or avatar ~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$')),
  bio text not null default '' check (length(bio) <= 180)
);
insert into public.profiles(player) values ('Luke'), ('Ben');
create table public.player_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  player text not null unique references public.profiles(player)
);
create table public.entries (
  id uuid primary key default gen_random_uuid(),
  player text not null references public.profiles(player),
  amount_cents integer not null check (amount_cents between 1 and 1000000000),
  category text not null check (length(btrim(category)) between 1 and 60 and category = btrim(category)),
  earned_on date not null,
  note text not null default '' check (length(note) <= 500),
  created_at timestamptz not null default now()
);
create index entries_date_idx on public.entries(earned_on, player);
create index entries_player_recent_idx on public.entries(player,created_at desc);
create table public.entry_audit (
  id bigint generated always as identity primary key,
  player text not null references public.profiles(player),
  action text not null check(action in ('UPDATE','DELETE')),
  before jsonb not null,
  after jsonb,
  changed_at timestamptz not null default now()
);
-- Security definer functions have a fixed search path and use fully qualified tables.
create function project365_private.current_player() returns text language sql stable security definer set search_path = '' as $$
  select player from public.player_accounts where user_id = auth.uid()
$$;
create function project365_private.open_earning_date(d date) returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(d >= c.start_date and d <= (now() at time zone 'America/Toronto')::date
    and ((d - c.start_date) % 372) between 0 and 364
    and (now() at time zone 'America/Toronto')::date <= c.start_date + (((d - c.start_date) / 372) * 372) + 371, false)
  from public.competition c where c.id = 1
$$;
create function public.public_daily_totals() returns table(player text, earned_on date, category text, amount_cents bigint)
  language sql stable security definer set search_path = '' as $$
  select e.player,e.earned_on,lower(regexp_replace(btrim(e.category),'\s+',' ','g')) as category,sum(e.amount_cents)::bigint
  from public.entries e group by e.player,e.earned_on,lower(regexp_replace(btrim(e.category),'\s+',' ','g'))
  order by e.earned_on,e.player,category
$$;
create function project365_private.track_entry_change() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if TG_OP = 'UPDATE' then
    if new.id <> old.id or new.player <> old.player or new.created_at <> old.created_at then
      raise exception 'Immutable entry identity';
    end if;
    insert into public.entry_audit(player,action,before,after) values(old.player,TG_OP,to_jsonb(old),to_jsonb(new));
    return new;
  end if;
  insert into public.entry_audit(player,action,before) values(old.player,TG_OP,to_jsonb(old));
  return old;
end $$;
create trigger audit_entry before update or delete on public.entries for each row execute function project365_private.track_entry_change();
alter table public.competition enable row level security;
alter table public.profiles enable row level security;
alter table public.player_accounts enable row level security;
alter table public.entries enable row level security;
alter table public.entry_audit enable row level security;
-- Remove inherited broad grants, then grant only required operations.
revoke all on public.competition,public.profiles,public.player_accounts,public.entries,public.entry_audit from public,anon,authenticated;
grant select on public.competition,public.profiles to anon,authenticated;
grant update(avatar,bio) on public.profiles to authenticated;
grant select on public.player_accounts,public.entries,public.entry_audit to authenticated;
grant insert(player,amount_cents,category,earned_on,note), update(amount_cents,category,earned_on,note), delete on public.entries to authenticated;
-- Client never sets id or created_at; database owns both. Frontend must omit player from UPDATE.
revoke all on function project365_private.current_player() from public,anon,authenticated;
revoke all on function project365_private.open_earning_date(date) from public,anon,authenticated;
revoke all on function public.public_daily_totals() from public,anon,authenticated;
revoke all on function project365_private.track_entry_change() from public,anon,authenticated;
grant execute on function project365_private.current_player(),project365_private.open_earning_date(date) to authenticated;
grant execute on function public.public_daily_totals() to anon,authenticated;
create policy read_competition on public.competition for select to anon,authenticated using (true);
create policy public_profiles on public.profiles for select to anon,authenticated using (true);
create policy own_profile on public.profiles for update to authenticated using (player = (select project365_private.current_player())) with check (player = (select project365_private.current_player()));
create policy own_account_mapping on public.player_accounts for select to authenticated using (user_id = (select auth.uid()));
create policy players_read_entries on public.entries for select to authenticated using ((select project365_private.current_player()) is not null);
create policy own_insert on public.entries for insert to authenticated with check (player = (select project365_private.current_player()) and project365_private.open_earning_date(earned_on));
create policy own_update on public.entries for update to authenticated using (player = (select project365_private.current_player()) and project365_private.open_earning_date(earned_on)) with check (player = (select project365_private.current_player()) and project365_private.open_earning_date(earned_on));
create policy own_delete on public.entries for delete to authenticated using (player = (select project365_private.current_player()) and project365_private.open_earning_date(earned_on));
create policy players_read_audit on public.entry_audit for select to authenticated using ((select project365_private.current_player()) is not null);
commit;
-- After inviting Luke and Ben through Auth, run with real IDs (not emails/passwords):
-- insert into public.player_accounts (user_id,player) values ('LUKE-AUTH-UUID','Luke'),('BEN-AUTH-UUID','Ben');
-- Before real entries exist, change provisional start if needed:
-- update public.competition set start_date = '2026-12-14' where id = 1;
