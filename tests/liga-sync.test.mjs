// Tests für scripts/liga-sync.mjs (Node-Testrunner, ohne Zusatzpakete)
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { parseIcs, parseFootstats, seasonOf } from '../scripts/liga-sync.mjs';

const fx = name => readFileSync(new URL(`./fixtures/${name}`, import.meta.url), 'utf8');
const NOW = new Date('2026-11-25T12:00:00Z');

test('Kalender: Spiele, Zeiten, Ort und Status werden gelesen', () => {
  const games = parseIcs(fx('spielplan.ics'));
  assert.equal(games.length, 2);
  const [a, b] = games;
  assert.deepEqual(
    { nr: a.match_no, date: a.date, time: a.time, home: a.home, away: a.away, venue: a.venue, status: a.status },
    { nr: '900001', date: '2027-04-10', time: '20:15:00', home: 'FC Test II', away: 'FC Beispiel III', venue: 'Sportplatz Test, Testdorf - 1', status: 'noch nicht ausgetragen' }
  );
  assert.match(a.competition, /5\. Liga - Gruppe\s+3/);
  assert.equal(b.time, '', 'Anstoss 00:00 heisst «noch offen»');
  assert.equal(b.status, 'neu angesetzt');
  assert.equal(b.home, 'FC Muster IV');
  assert.equal(b.away, 'FC Test II');
});

test('Footstats, altes Format: Tabelle mit Form und Resultate mit Datum', () => {
  const r = parseFootstats(fx('footstats-alt.html'), 'Gruppe 3', NOW);
  assert.equal(r.table.length, 5);
  assert.equal(r.table[1].team, 'FC Test II');
  assert.deepEqual([r.table[1].t, r.table[1].gt, r.table[1].diff, r.table[1].pkt], [32, 11, 21, 18]);
  assert.equal(r.table[0].form, 'WWWWW');
  assert.equal(r.results.length, 2);
  assert.deepEqual(r.results[0], { date: '2026-10-24', home: 'FC Test II', away: 'SC Probe II', home_goals: 4, away_goals: 1 });
  assert.deepEqual(r.schedule, [{ date: '2027-04-10', time: '', home: 'FC Test II', away: 'FC Beispiel III' }]);
});

test('Footstats, neues Format: Tabelle, Resultate ohne Datum, Termine mit Zeit', () => {
  const r = parseFootstats(fx('footstats-neu.html'), 'Gruppe 3', NOW);
  assert.deepEqual(r.table.map(x => x.team), ['FC Muster IV', 'FC Test II', 'FC Beispiel III', 'SC Probe II', 'FC Vorlage III']);
  const t = r.table[1];
  assert.deepEqual([t.sp, t.s, t.u, t.n, t.t, t.gt, t.diff, t.pkt], [9, 6, 2, 1, 32, 11, 21, 18]);
  assert.equal(r.results.length, 2);
  assert.deepEqual(r.results[0], { date: null, home: 'FC Test II', away: 'SC Probe II', home_goals: 4, away_goals: 1 });
  assert.equal(r.schedule.length, 2);
  assert.deepEqual(r.schedule[0], { date: '2027-04-10', time: '20:15', home: 'FC Test II', away: 'FC Beispiel III' });
});

test('Footstats: andere Gruppen werden nicht verwechselt', () => {
  const r = parseFootstats(fx('footstats-neu.html'), 'Gruppe 3', NOW);
  assert.ok(!r.table.some(x => x.team === 'FC Anderswo'));
  assert.ok(!r.results.some(x => x.home === 'FC Irgendwo'));
});

test('Footstats: fehlende Gruppe gibt eine klare Fehlermeldung', () => {
  assert.throws(() => parseFootstats(fx('footstats-neu.html'), 'Gruppe 9', NOW), /Gruppe 9/);
});

test('Saison beginnt im Juli', () => {
  assert.equal(seasonOf(new Date('2026-07-01')), 2026);
  assert.equal(seasonOf(new Date('2027-04-10')), 2026);
  assert.equal(seasonOf(new Date('2026-06-30')), 2025);
});
