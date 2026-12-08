-- UPDATE 03: Liga-Daten (Spielplan, Tabelle, Resultate)
-- Einmal im SQL Editor ausführen, zuerst in der Test-, dann in der Live-Datenbank.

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
