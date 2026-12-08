-- UPDATE 04: Footstats hat die Seite umgebaut. Resultate werden neu pro Saison und Paarung gespeichert.
-- Einmal im SQL Editor ausführen, in der Test- UND in der Live-Datenbank (vor dem neuen Skript).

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
