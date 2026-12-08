-- Aufstellungs-App: Datenbank einrichten
-- Dieses ganze Skript in Supabase unter "SQL Editor" einfügen und "Run" klicken.
-- Es kann gefahrlos mehrmals ausgeführt werden.

-- 1) Liste der freigeschalteten Coaches (nur diese E-Mails haben Zugriff)
create table if not exists public.coaches (
  email text primary key
);
alter table public.coaches enable row level security;
-- Keine Policies: Die Tabelle ist von aussen weder les- noch schreibbar.


-- 2) Spieler und Trainerteam
create table if not exists public.players (
  id uuid primary key default gen_random_uuid(),
  sp_user_id text unique,            -- ID aus SpielerPlus (leer bei Gästen)
  sp_name text not null default '',  -- Name, wie er in SpielerPlus steht
  sp_roles text not null default '',
  first_name text not null default '',
  last_name text not null default '',
  nickname text not null default '',
  positions text[] not null default '{}',
  role text not null default 'spieler' check (role in ('spieler', 'spielertrainer', 'trainer')),
  out_kind text check (out_kind in ('lazarett', 'sonder')),  -- "Ausser Gefecht"
  out_title text not null default '',
  out_from date,
  out_until date,
  is_guest boolean not null default false,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

-- 3) Termine (Trainings und Spiele), eindeutig über Art + Datum
create table if not exists public.events (
  id uuid primary key default gen_random_uuid(),
  sp_key text unique not null,       -- z.B. "training|2026-10-22"
  kind text not null check (kind in ('training', 'spiel')),
  team_name text not null default '',
  name text not null default '',
  date date not null,
  time_start text not null default '',
  time_meet text not null default '',
  opponent text not null default '',
  home_away text not null default '',  -- 'heim' oder 'auswaerts'
  venue text not null default '',      -- Spielort (für Karte und Wetter)
  created_at timestamptz not null default now()
);

-- 4) Rückmeldungen aus SpielerPlus (yes, no, unsure, absence, none)
create table if not exists public.participations (
  event_id uuid not null references public.events(id) on delete cascade,
  player_id uuid not null references public.players(id) on delete cascade,
  status text not null default 'yes',
  primary key (event_id, player_id)
);

-- 5) Von Hand korrigierte Trainingsanwesenheit (hat Vorrang vor Imports)
create table if not exists public.attendance_overrides (
  event_id uuid not null references public.events(id) on delete cascade,
  player_id uuid not null references public.players(id) on delete cascade,
  present boolean not null,
  updated_by_email text default (auth.jwt() ->> 'email'),
  updated_at timestamptz not null default now(),
  primary key (event_id, player_id)
);

-- 6) Trainingsplan und abgesagte Trainings
create table if not exists public.training_periods (
  id uuid primary key default gen_random_uuid(),
  start_date date not null,
  end_date date not null,
  weekdays int[] not null default '{}',  -- 0 = Montag … 6 = Sonntag
  created_at timestamptz not null default now()
);
create table if not exists public.training_cancellations (
  date date primary key,
  note text not null default ''
);

-- 7) Aufstellungen
create table if not exists public.lineups (
  id uuid primary key default gen_random_uuid(),
  event_id uuid references public.events(id) on delete cascade,
  title text not null default '',
  data jsonb not null default '{}'::jsonb,
  created_by_email text default (auth.jwt() ->> 'email'),
  updated_by_email text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 7b) Konten: Profile, Benutzernamen, Login

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null check (username ~ '^[a-z0-9._-]{2,30}$'),
  display_name text not null default '',
  player_id uuid references public.players(id) on delete set null,
  created_at timestamptz not null default now()
);

-- Coach = hat ein Profil (neu) oder steht mit E-Mail in der alten Coach-Liste
create or replace function public.is_coach()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.profiles where user_id = auth.uid())
      or exists (select 1 from public.coaches
                 where lower(email) = lower(coalesce(auth.jwt() ->> 'email', '')));
$$;
revoke all on function public.is_coach() from public, anon;
grant execute on function public.is_coach() to authenticated;

alter table public.profiles enable row level security;
drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles for select to authenticated using (public.is_coach());
drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Für den Login: Benutzername → hinterlegte Login-Adresse
create or replace function public.login_email(p_username text)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select u.email from public.profiles p join auth.users u on u.id = p.user_id
  where p.username = lower(trim(p_username));
$$;
revoke all on function public.login_email(text) from public;
grant execute on function public.login_email(text) to anon, authenticated;

-- Nur für den Admin im SQL Editor: Coach freischalten bzw. Benutzernamen setzen
create or replace function public.add_coach(p_username text, p_email text, p_name text default '')
returns text
language plpgsql
security definer
set search_path = public
as $$
declare v_uid uuid;
begin
  select id into v_uid from auth.users where lower(email) = lower(trim(p_email));
  if v_uid is null then
    raise exception 'Kein Login mit der E-Mail % gefunden. Zuerst unter Authentication → Users anlegen.', p_email;
  end if;
  insert into public.profiles (user_id, username, display_name)
  values (v_uid, lower(trim(p_username)), coalesce(p_name, ''))
  on conflict (user_id) do update
    set username = excluded.username,
        display_name = case when excluded.display_name <> '' then excluded.display_name else public.profiles.display_name end;
  return 'OK: ' || lower(trim(p_username)) || ' kann sich jetzt anmelden.';
end;
$$;
revoke all on function public.add_coach(text, text, text) from public, anon, authenticated;

-- Aufstellungen: wer hat erstellt / geändert (für die Namensanzeige)
alter table public.lineups add column if not exists created_by uuid default auth.uid();
alter table public.lineups add column if not exists updated_by uuid;

-- 8) Zugriffsregeln: nur eingeloggte Coaches dürfen lesen und schreiben
do $$
declare t text;
begin
  foreach t in array array['players', 'events', 'participations', 'attendance_overrides',
                           'training_periods', 'training_cancellations', 'lineups'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists coach_all on public.%I', t);
    execute format(
      'create policy coach_all on public.%I for all to authenticated using (public.is_coach()) with check (public.is_coach())', t);
  end loop;
end $$;

-- 8b) Liga-Daten (Spielplan, Tabelle, Resultate; befüllt vom GitHub-Job)
create table if not exists public.fixtures (
  match_no text primary key,             -- Spielnummer des Verbands
  date date not null,
  time text not null default '',         -- leer = noch nicht festgelegt
  home text not null,
  away text not null,
  venue text not null default '',
  status text not null default '',       -- z.B. «noch nicht ausgetragen», «neu angesetzt»
  competition text not null default '',
  updated_at timestamptz not null default now()
);
create table if not exists public.league_table (
  group_name text primary key,
  rows jsonb not null default '[]'::jsonb,
  fetched_at timestamptz not null default now()
);
create table if not exists public.results (
  date date not null,
  home text not null,
  away text not null,
  home_goals int,
  away_goals int,
  source text not null default 'footstats',
  primary key (date, home, away)
);
create table if not exists public.sync_log (
  id bigint generated always as identity primary key,
  ran_at timestamptz not null default now(),
  ok boolean not null default true,
  message text not null default ''
);
do $$
declare t text;
begin
  foreach t in array array['fixtures', 'league_table', 'results', 'sync_log'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists coach_all on public.%I', t);
    execute format(
      'create policy coach_all on public.%I for all to authenticated using (public.is_coach()) with check (public.is_coach())', t);
  end loop;
end $$;

-- 8c) Liga-Daten, Ergänzung (Update 04)
-- Termine der ganzen Gruppe (von Footstats «Nächste Spiele»), liefert später das Datum der Resultate
create table if not exists public.group_schedule (
  season text not null,
  home text not null,
  away text not null,
  date date not null,
  time text not null default '',
  primary key (season, home, away)
);
alter table public.group_schedule enable row level security;
drop policy if exists coach_all on public.group_schedule;
create policy coach_all on public.group_schedule for all to authenticated using (public.is_coach()) with check (public.is_coach());

-- Resultate: eindeutig pro Saison und Paarung statt pro Datum (Footstats zeigt kein Datum mehr)
alter table public.results add column if not exists season text not null default '';
alter table public.results add column if not exists date_approx boolean not null default false;
update public.results
  set season = case when extract(month from date) >= 7 then extract(year from date)::int else extract(year from date)::int - 1 end::text
  where season = '';
alter table public.results drop constraint if exists results_pkey;
alter table public.results add column if not exists id bigint generated always as identity;
do $$ begin
  alter table public.results add primary key (id);
exception when invalid_table_definition then null; end $$;
create unique index if not exists results_season_pair on public.results (season, home, away);

-- 8d) Übungen (Update 05)
create table if not exists public.exercises (
  id uuid primary key default gen_random_uuid(),
  title text not null default '',
  category text not null default '',
  data jsonb not null default '{}'::jsonb,   -- Feld, Objekte, Schritte, Infos
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.training_exercises (
  date date not null,
  exercise_id uuid not null references public.exercises(id) on delete cascade,
  position int not null default 0,
  primary key (date, exercise_id)
);
do $$
declare t text;
begin
  foreach t in array array['exercises', 'training_exercises'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists coach_all on public.%I', t);
    execute format(
      'create policy coach_all on public.%I for all to authenticated using (public.is_coach()) with check (public.is_coach())', t);
  end loop;
end $$;

-- 9) Startplan (nur wenn noch kein Plan existiert; später in der App änderbar)
insert into public.training_periods (start_date, end_date, weekdays)
select * from (values
  ('2026-08-01'::date, '2026-10-26'::date, '{1,3}'::int[]),  -- Di + Do
  ('2026-10-27'::date, '2026-11-30'::date, '{3}'::int[]),    -- Do
  ('2026-12-01'::date, '2027-02-28'::date, '{2}'::int[])     -- Mi (Halle)
) v
where not exists (select 1 from public.training_periods);

-- 10) Coaches freischalten (nach dem Anlegen unter Authentication → Users):
-- select public.add_coach('benutzername', 'benutzername@scm2.invalid', 'Vorname Nachname');
