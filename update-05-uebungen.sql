-- UPDATE 05: Übungsplaner
-- Einmal im SQL Editor ausführen, zuerst in der Test-, später (vor dem Merge) in der Live-Datenbank.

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
