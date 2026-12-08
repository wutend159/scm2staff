# Aufstellungs-App SCM II: Regeln für Claude

## Branches
- **Nie direkt auf `main` arbeiten oder pushen.** Jede Aufgabe auf einem eigenen Branch, abgezweigt von `dev`; Pull Request immer nach `dev`.
- `main` ist live (GitHub Pages). Nur der Besitzer mergt `dev` → `main`.
- Cloudflare Pages baut `dev` (Testumgebung mit Test-Datenbank).

## Aufbau
- Statische Web-App ohne Build: `index.html`, `app.js`, `styles.css`, `config.js`.
- Datenbank: Supabase. Schema in `supabase.sql` (komplett) plus nummerierte Update-Skripte `update-NN-*.sql`.
- Täglicher Job: `.github/workflows/liga-sync.yml` + `scripts/liga-sync.mjs` (Spielplan IFV, Tabelle Footstats).

## Wichtige Regeln
- **`config.js` nicht ändern**, ausser es ist ausdrücklich verlangt. Sie enthält die Zugangsdaten für live und test.
- **Keine echten Personendaten ins Repository** (öffentlich!). Testdaten nur erfunden.
- Datenbank-Änderungen: immer ein neues `update-NN-*.sql` (idempotent, `if not exists`) **und** dieselbe Änderung in `supabase.sql`. Im PR-Text deutlich schreiben, dass das Update vor dem Merge in Test- und Live-Datenbank ausgeführt werden muss.
- Neue Tabellen: Row Level Security mit der Policy `coach_all` (siehe `supabase.sql`). Später kommen Spieler als Nutzer dazu: Rechte so bauen, dass eine Rolle «Spieler» ergänzt werden kann.
- Geheime Schlüssel (`sb_secret_…`, `service_role`) nie in den Code.
- Oberfläche auf Deutsch (Schweiz, «ss» statt «ß»). Schlicht halten: keine unnötigen Beschreibungen, nichts Überladenes.
- Muss am Handy gut funktionieren; Bearbeiten komplexer Dinge (Übungen) darf auf den PC ausgerichtet sein.

## Vor jedem Pull Request
- `npm test` laufen lassen und neue Funktionen mit Tests in `tests/` abdecken (nur erfundene Daten in `tests/fixtures/`).
- Im PR-Text kurz: was geändert, wie testen, ob ein SQL-Update nötig ist.
