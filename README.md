# Aufstellungs-App

Eine kleine Webseite für das Trainerteam: Teilnahmen aus SpielerPlus importieren, Trainingspräsenz ansehen und Aufstellungen für das nächste Spiel per Drag & Drop erstellen.

## Ausprobieren ohne Einrichtung

Öffne `index.html` direkt im Browser (Doppelklick). Solange in `config.js` nichts eingetragen ist, läuft die App im **Demo-Modus**: Alles funktioniert, aber die Daten bleiben nur in deinem Browser.

## Einrichtung für das ganze Trainerteam (ca. 20–30 Minuten)

### 1. Supabase-Projekt anlegen (Datenbank und Login)

1. Auf [supabase.com](https://supabase.com) ein kostenloses Konto erstellen.
2. **New project** anlegen. Name z.B. `aufstellung`, ein sicheres Datenbank-Passwort wählen (gut aufbewahren, wird im Alltag aber nicht gebraucht), Region in Europa wählen (z.B. Frankfurt oder Zürich, falls angeboten).
3. Warten, bis das Projekt bereit ist (1–2 Minuten).

### 2. Datenbank einrichten

1. Links auf **SQL Editor** gehen.
2. Den ganzen Inhalt von `supabase.sql` hineinkopieren und **Run** klicken. Es sollte „Success“ erscheinen.

### 3. Registrierung sperren

Damit sich niemand selbst ein Konto anlegen kann:

1. **Authentication** → **Sign In / Providers** (je nach Version auch unter *Settings*).
2. **Allow new users to sign up** ausschalten und speichern.
3. Kontrollieren, dass der Provider **Email** eingeschaltet ist.

### 4. Coaches anlegen

Für jeden Coach (auch für dich):

1. **Authentication** → **Users** → **Add user** → **Create new user**.
2. Als E-Mail die echte Adresse eintragen oder, falls keine hinterlegt werden soll, eine Platzhalter-Adresse nach dem Muster `benutzername@scm2.invalid`. Dazu ein Startpasswort und **Auto Confirm User** anhaken.
3. Im **SQL Editor** den Coach freischalten und den Benutzernamen setzen:

```sql
select public.add_coach('benutzername', 'benutzername@scm2.invalid', 'Vorname Nachname');
```

Danach meldet sich der Coach mit seinem Benutzernamen und dem Startpasswort an. Unter 👤 (oben rechts) kann er Name, Benutzername und Passwort selbst ändern.

Einen Coach entfernen: unter *Users* löschen. Das Profil verschwindet automatisch mit.
Passwort vergessen: unter *Users* den Coach löschen, neu anlegen und `add_coach` erneut ausführen.

### 5. Zugangsdaten in `config.js` eintragen

1. In Supabase auf **Project Settings** → **API** (bzw. **API Keys**) gehen.
2. Die **Project URL** und den **anon public** bzw. **publishable** Schlüssel in `config.js` unter `environments.live` eintragen.
3. Bei `hosts` die Adresse deiner GitHub-Seite ohne `https://` eintragen, z.B. `"dein-name.github.io"`.

**Wichtig:** Niemals den Schlüssel *service_role* bzw. *secret* verwenden. Der anon-Schlüssel darf öffentlich sein, weil die Datenbank nur eingeloggten, freigeschalteten Coaches etwas zeigt.

### 6. Auf GitHub veröffentlichen

1. Auf [github.com](https://github.com) ein Konto erstellen und ein **neues Repository** anlegen, z.B. `aufstellung`, Sichtbarkeit **Public**. (GitHub Pages ist mit privaten Repos nur im bezahlten Abo möglich. Das ist hier kein Problem: Im Repo liegt nur der Code, keine Spielerdaten.)
2. **Add file** → **Upload files** und diese Dateien hochladen: `index.html`, `app.js`, `styles.css`, `config.js` (mit deinen Werten). Die Dateien `supabase.sql` und `README.md` sind optional.
3. **Settings** → **Pages** → bei *Source* **Deploy from a branch** wählen, Branch **main**, Ordner **/ (root)**, speichern.
4. Nach 1–2 Minuten ist die App erreichbar unter `https://DEIN-NAME.github.io/aufstellung/`. Diesen Link an die Coaches schicken.

**Alternativ GitLab:** Projekt anlegen (darf dort auch privat sein), alle Dateien inklusive `.gitlab-ci.yml` hochladen. Die Seite wird automatisch gebaut; den Link findest du unter **Deploy** → **Pages**.

## Im Alltag

1. **Trainings:** Nach dem Training in SpielerPlus die Teilnahmen des Termins als CSV exportieren und im Tab **Import** hochladen. Wer in der CSV steht, war dabei. Mehrere Dateien auf einmal gehen auch.
2. **Spiel:** Nach Ablauf der Abstimmzeit die Teilnahmen des Spiels exportieren und hochladen. Wird ein Termin erneut importiert, ersetzt der neue Stand den alten.
3. **Ab und zu (z.B. monatlich):** Den Statistik-Export über einen längeren Zeitraum hochladen. Er enthält auch Absagen, Unsichere und Absences und füllt Lücken.
4. Im Tab **Spieler** einmalig Namen, Spitznamen und Positionen ergänzen.
5. Im Tab **Aufstellung** eine neue Aufstellung erstellen, Formation wählen und Spieler aufs Feld ziehen. Eine leere Position antippen zeigt zuerst die Spieler mit genau dieser Position, dann die, die sie zusätzlich abdecken. Einen Spieler auf dem Feld antippen zeigt auf dieselbe Weise passende Ersatzleute; ein Tipp auf einen davon wechselt ihn ein. Am Handy: erst den Spieler antippen, dann die Position.
6. **Bild exportieren** erstellt ein PNG für den Team-Chat. Gegner, Datum und Uhrzeit lassen sich einzeln abwählen. Präsenzwerte erscheinen nie im Bild.

### Spieltag

Der Tab **Aufstellung** zeigt das gewählte Spiel als Spieltag: Gegner, Heim oder auswärts, Spielort mit Kartenlink, Treffpunkt, Anzahl Zusagen und die Wetterprognose zum Anpfiff (ab etwa 16 Tagen vorher). Über **Spielinfos** trägst du Gegner, Heim/Auswärts, Spielort und Zeiten ein.

- **Hauptaufstellung:** Pro Spiel gibt es eine Hauptaufstellung, die direkt auf der Seite zu sehen ist, und bei Bedarf **Varianten**.
- **Letzte übernehmen:** Übernimmt Formation, Startelf und Bank vom letzten Spiel. Wer nicht zugesagt hat, wird entfernt.
- **Definitiv:** Im Editor «Als definitiv markieren». Pro Spiel ist immer nur eine Aufstellung definitiv.
- **Warnungen:** z.B. zu wenig Spieler, kein Torhüter, freie Positionen, Spieler auf fremder Position, kein Abwehrspieler auf der Bank.
- **Tabelle:** Ist in `config.js` bei `ifvWidgetUrl` die Adresse des offiziellen Club-Widgets von football.ch eingetragen, erscheinen Tabelle und Resultate der Gruppe unten auf der Seite.

### Übungen

Im Tab **Übungen** liegt die Übungsbibliothek. Erstellen geht am besten am Computer, anschauen auch am Handy.

- **Aufstellung:** Feld wählen (ganzes Feld, halbes Feld oder freie Fläche mit eigener Grösse), dann Spieler (3 Teamfarben, Buchstabe oder ohne Kennzeichen), Ball, Pfosten, Tor, Minitor, Dummy oder Zone hinzufügen und verschieben.
- **Schritte:** «+ Schritt», dann eine Aktion wählen (Pass, Lauf, Dribbling, Schuss), den Spieler und das Ziel anklicken. Mehrere Aktionen im selben Schritt laufen gleichzeitig ab. Ein Pass auf einen Spieler, der im selben Schritt läuft, geht automatisch in seinen Lauf.
- **Rotation:** «+ Rotation» legt fest, auf welchen Startplatz jeder Spieler danach wechselt.
- **Ansehen:** ▶ spielt die Übung ab, ◀ ▶▏ gehen schrittweise, «Übersicht» zeigt alle Pfeile mit Schrittnummern.
- **Im Training:** Im Tab **Trainings** öffnet 📋 bei einem Training die Liste der geplanten Übungen.

### Trainingsplan

Im Tab **Trainings** stehen die Zeiträume mit den Trainingstagen (vorausgefüllt: Di + Do bis 26.10., Do bis 30.11., Mi in der Halle bis Ende Februar). Darunter sind alle Trainings aufgelistet:

- **Absagen:** Ein abgesagtes Training erscheint als grauer Punkt und zählt für niemanden.
- **Daten fehlen:** Für ein geplantes Training wurde noch nichts importiert. Entweder importieren oder absagen.
- **Spiel statt Training:** Findet an einem Trainingstag ein Spiel statt, entfällt das Training automatisch.
- **Anwesenheit:** Öffnet die Liste aller Spieler für dieses Training zum Abhaken.

### So wird die Präsenz berechnet

Gezählt werden die letzten 1 bis 4 Wochen mit Training (umschaltbar). Wochen ohne Training, etwa über Weihnachten, werden übersprungen. Trainings derselben Woche zählen gleich viel, egal an welchem Tag. Die jüngste Woche zählt am meisten, jede ältere eins weniger. Absagen, Unsichere, Absences und fehlende Antworten zählen als nicht dabei.

Nicht gezählt werden Trainings, bevor jemand zum ersten Mal reagiert hat (Neuzugänge), sowie die Zeit, in der jemand **ausser Gefecht** ist.

Ein Klick auf einen Spieler im Tab **Präsenz** öffnet seine Trainings mit Häkchen. Von Hand gesetzte Häkchen haben Vorrang vor späteren Imports und lassen sich zurücksetzen.

### Rollen und «Ausser Gefecht»

- **Rolle:** Spieler, Spielertrainer oder Trainer. Beim Trainer spielt die Präsenz keine Rolle. Das Trainerteam lässt sich in der Aufstellung mit einem Klick dazuholen, auch ohne Zusage.
- **Ausser Gefecht:** Im Tab **Präsenz** unten über «Jemanden ausser Gefecht melden»: 🩼 Lazarett oder 🏋️ Sonderaufgabe, mit eigenem Titel (z.B. «Fitnesscoach») und optionalem Comeback-Datum. In dieser Zeit zählen die Trainings nicht. Ab dem Comeback ist die Person automatisch wieder dabei und bekommt beim nächsten Spiel ein «Comeback! 🎉».

### Positionen

Pro Spieler werden die eigenen Positionen erfasst. Einige decken automatisch weitere ab, aber nur in eine Richtung: OM auch ZM und ST, DM auch ZM und IV, LM auch LF, RM auch RF, LV auch LM, RV auch RM. Ein oranger Rand auf dem Feld heisst: Weder die Position noch eine abgedeckte passt.

## Gut zu wissen

- Kostenlose Supabase-Projekte werden nach längerer Inaktivität (ca. einer Woche ohne Zugriff) pausiert. Dann im Supabase-Dashboard auf **Restore** klicken; die Daten bleiben erhalten.
- Beim Import werden nur Name, SpielerPlus-ID, Rolle und Rückmeldung gespeichert. E-Mail-Adressen und Telefonnummern aus der CSV werden verworfen.
- Wenn zwei Coaches gleichzeitig dieselbe Aufstellung bearbeiten, gewinnt die zuletzt gespeicherte Version. Am besten erstellt jeder seine eigene oder nutzt **Duplizieren**.

## Entwickeln mit Branches und Testumgebung

- **`main`** ist die Version, die alle nutzen (GitHub Pages). **`dev`** ist für Experimente.
- Die `config.js` enthält zwei Datenbanken: **live** gilt nur auf der GitHub-Adresse, **test** überall sonst. Auf der Testadresse steht oben ein gelbes **TEST**.
- Die `config.js` bleibt auf GitHub immer stehen und ist in beiden Branches gleich.

### Einmalig einrichten

1. **Test-Datenbank:** In Supabase ein zweites Projekt anlegen (z.B. `aufstellung-test`), dort `supabase.sql` ausführen, einen Test-Login anlegen und mit `add_coach` freischalten. URL und Schlüssel in `config.js` unter `environments.test` eintragen.
2. **Branch `dev`:** Auf GitHub im Repository oben links auf das Branch-Menü (`main`) klicken, `dev` eintippen und **Create branch: dev from main** wählen.
3. **Cloudflare Pages:** Auf [dash.cloudflare.com](https://dash.cloudflare.com) ein Gratis-Konto anlegen, dann **Workers & Pages** → **Create** → **Pages** → **Connect to Git** und das Repository auswählen. Bei den Build-Einstellungen kein Framework, keinen Build-Befehl und als Ausgabeordner `/` wählen. Danach bekommt jeder Branch automatisch eine eigene Vorschau-Adresse, z.B. `dev.aufstellung.pages.dev`. (Die Menüs bei Cloudflare ändern ab und zu ihre Namen; sinngemäss ist es immer «Pages-Projekt mit Git verbinden».)

### Ablauf bei einer neuen Version

1. Neue Dateien in den Branch **`dev`** hochladen (vor «Add file» oben den Branch `dev` auswählen).
2. Auf der Cloudflare-Vorschau mit der Test-Datenbank ausprobieren.
3. Braucht die Version ein Datenbank-Update, das Update-Skript zuerst in der **Test**-Datenbank ausführen.
4. Wenn alles passt: Update-Skript in der **Live**-Datenbank ausführen, dann auf GitHub **Pull requests** → **New pull request** → `dev` nach `main` → **Merge**.

## Liga-Daten (täglicher GitHub-Job)

Der Job `.github/workflows/liga-sync.yml` läuft jeden Morgen und holt:

- den **Spielplan** aus dem Kalender-Abo des IFV (Gegner, Anpfiff, Spielort, Status wie «neu angesetzt»),
- **Tabelle und Resultate** der Gruppe 3 von footstats.ch.

Alles landet in Supabase. Die App ergänzt damit die Spiele aus SpielerPlus automatisch (nur Felder, die du nicht selbst ausgefüllt hast) und zeigt auf der Spieltag-Seite Tabelle, Form und Resultate des Gegners, den Direktvergleich und nach dem Spiel das Resultat. Weil der Job jeden Tag schreibt, wird das Supabase-Projekt nicht mehr wegen Inaktivität pausiert. Für öffentliche Repositories ist GitHub Actions gratis.

### Einrichten

1. **Datenbank:** `update-03-liga.sql` und `update-04-liga-neu.sql` in der Test- und in der Live-Datenbank ausführen.
2. **Geheime Schlüssel:** In Supabase unter **Project Settings → API Keys** den **secret**-Schlüssel (`sb_secret_…`, bzw. bei älteren Projekten `service_role`) kopieren, je einmal für Live und Test. Diese Schlüssel **nie** in `config.js` eintragen!
3. **GitHub Secrets:** Im Repository **Settings → Secrets and variables → Actions → New repository secret**, vier Einträge:
   - `SUPABASE_URL` und `SUPABASE_SERVICE_KEY` (Live)
   - `SUPABASE_URL_TEST` und `SUPABASE_SERVICE_KEY_TEST` (Test)
4. **Dateien:** `scripts/liga-sync.mjs` und `.github/workflows/liga-sync.yml` müssen in **main** liegen (sonst startet GitHub den Job nicht) und zum Testen auch in **dev**.

Der Job schreibt in die **Live**-Datenbank, wenn er auf `main` läuft, sonst in die **Test**-Datenbank.

### Von Hand starten und kontrollieren

Im Repository **Actions → Liga-Daten → Run workflow**, Branch wählen, starten. Nach einer halben Minute zeigt ein grüner Haken, dass alles geklappt hat. Beim Klick auf den Lauf steht im Protokoll z.B. `Spielplan: 8 Spiele · Tabelle: 9 Teams, Resultate: 5`. In der App steht unten auf der Spieltag-Seite «Liga-Daten: Stand …».

### Gut zu wissen

- Schlägt ein Abruf fehl, schickt GitHub dir eine E-Mail, und die App zeigt den Fehler unten auf der Spieltag-Seite.
- Ändert footstats.ch den Aufbau der Seite, findet der Job die Tabelle nicht mehr. Der Job speichert die abgerufene Seite dann unter **Artifacts → footstats-debug** (7 Tage). Bitte diese Datei und das Protokoll schicken, damit das Skript angepasst werden kann.
- Der Job läuft zweimal täglich (morgens und mittags) und versucht jeden Abruf bis zu dreimal. Klappt nur einer der beiden Teile, gibt es eine Warnung (gelb) statt eines Fehlers (rot).
- Footstats zeigt bei Resultaten kein Datum mehr. Der Job merkt sich deshalb die angekündigten Termine der Gruppe und ergänzt das Datum daraus. Fehlt es trotzdem, wird das Resultat ohne Datum angezeigt.
- Blockiert der Verband den Kalender-Abruf, den Spielplan einfach im Tab **Import** von Hand hochladen (.ics oder .csv).
- GitHub pausiert geplante Jobs in öffentlichen Repositories nach 60 Tagen ohne Änderung im Repository und schickt vorher eine E-Mail. Dann unter **Actions** auf **Enable workflow** klicken oder irgendeine kleine Änderung committen.
- Neue Saison: Ändert sich die Gruppe oder der Kalender-Link, beides oben in `scripts/liga-sync.mjs` anpassen (und `leagueGroup` in `config.js`).

## Tests

Bei jedem Pull Request nach `dev` oder `main` laufen automatisch Tests (**Actions → Tests**). Sie öffnen die App im Demo-Modus mit erfundenen Daten aus `tests/fixtures/` und prüfen Import, Präsenz-Gewichtung, Aufstellung, Übungen und die Handy-Ansicht sowie das Einlesen von Spielplan und Footstats-Seiten. Ein rotes ✗ heisst: nicht mergen. Bei einem Fehler liegt unter **Artifacts → test-bericht** ein Bericht mit Screenshots.

Lokal (falls Node installiert ist): `npm install`, `npx playwright install chromium`, dann `npm test`.

### main schützen

**Settings → Rules → Rulesets → New branch ruleset**, Ziel `main`, anhaken: **Require a pull request before merging** und **Require status checks to pass** mit dem Check **tests**. Dann lässt sich nur noch mergen, wenn alle Tests grün sind.
