-- UPDATE 02: Spieltag (Heim/Auswärts und Spielort)
-- Einmal im SQL Editor ausführen, zuerst in der Test-, dann in der Live-Datenbank.
alter table public.events add column if not exists home_away text not null default '';
alter table public.events add column if not exists venue text not null default '';
