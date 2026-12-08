-- UPDATE 01: Konto-Tab und Login mit Benutzername
-- Einmal im SQL Editor ausführen (bestehende Daten bleiben unverändert).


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

-- Danach pro Coach (E-Mail = die Adresse, mit der das Login in Supabase existiert):
-- select public.add_coach('benutzername', 'EMAIL', 'Vorname Nachname');
