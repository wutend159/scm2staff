// Browser-Tests: App im Demo-Modus mit erfundenen Daten.
import { test, expect } from '@playwright/test';

const FX = name => new URL(`./fixtures/${name}`, import.meta.url).pathname;
const DEMO_CONFIG = 'window.APP_CONFIG = { teamName: "TEST", initialPlayers: {} };';

// App öffnen: fester Tag, Demo-Modus, keine Anfragen nach aussen
async function openApp(page, { date = '2026-10-22T10:00:00+02:00' } = {}) {
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('dialog', d => d.accept());
  await page.clock.install({ time: new Date(date) });
  await page.route('**/config.js', r => r.fulfill({ body: DEMO_CONFIG, contentType: 'application/javascript' }));
  await page.route(/jsdelivr|googleapis|gstatic|open-meteo/, r => r.abort());
  await page.goto('/index.html');
  await expect(page.locator('.tab').first()).toBeVisible();
  return errors;
}
async function tab(page, name) { await page.locator(`.tab[data-tab="${name}"]`).click(); }
async function importFiles(page, files) {
  await tab(page, 'import');
  await page.locator('[data-on="files"]').setInputFiles(files);
  const btn = page.locator('[data-act="do-import"]').first();
  if (await btn.count()) { await btn.click(); await expect(page.locator('[data-act="do-import"]')).toHaveCount(0); }
}
const csvGame = (date, names) => {
  const head = '"team_id";"team_name";"event_name";"event_date_start";"event_date_end";"event_time_start";"event_time_meet";"event_time_end";"event_timezone";"event_address";"user_id";"user_name";"user_roles";"user_passnumber";"user_email";"user_phone";"user_address"';
  const rows = names.map(([id, n]) => `"777000";"FC Test II";"Spiel";"${date}";"";"15:00:00";"14:00:00";"";"Europe/Berlin";"";"${id}";"${n}";"Spieler";"";"";"";""`);
  return { name: `spiel-${date}.csv`, mimeType: 'text/csv', buffer: Buffer.from('﻿' + [head, ...rows].join('\n')) };
};
const presenceOf = (page, name) => page.locator('table.list tr', { hasText: name }).locator('.pct');

test('Import: Statistik- und Termin-Export', async ({ page }) => {
  const errors = await openApp(page);
  await tab(page, 'import');
  await page.locator('[data-on="files"]').setInputFiles(FX('statistik.csv'));
  // Teamabend (Event) wird standardmässig ignoriert
  const eventRow = page.locator('table.list tr', { hasText: 'Teamabend' });
  await expect(eventRow.locator('[data-on="pv-kind"]')).toHaveValue('ignore');
  await expect(page.locator('[data-act="do-import"]').first()).toHaveText('6 Termine importieren');
  await page.locator('[data-act="do-import"]').first().click();
  await importFiles(page, [FX('termin-spiel.csv'), FX('termin-training.csv')]);
  const imported = page.locator('.section table.list tbody tr');
  await expect(imported).toHaveCount(7); // 5 Trainings aus der Statistik + Di 20.10. + Spiel
  await tab(page, 'players');
  await expect(page.locator('tbody tr', { hasText: 'Max Muster' })).toHaveCount(1);
  expect(errors).toEqual([]);
});

test('Präsenz: Gewichtung, abgesagtes Training, ausser Gefecht', async ({ page }) => {
  const errors = await openApp(page);
  await importFiles(page, [FX('statistik.csv')]);
  await tab(page, 'presence');
  await page.locator('[data-act="nweeks"][data-n="3"]').click();
  await expect(presenceOf(page, 'Max Muster')).toHaveText('100%');
  await expect(presenceOf(page, 'Tim Test')).toHaveText('0%');
  // Luca nur in der jüngsten Woche (Gewicht 3 von 3+2·2+1·2 = 9)
  await expect(presenceOf(page, 'Luca Beispiel')).toHaveText('33%');

  // Training vom 22.10. absagen: diese Woche fällt weg, Luca hat dann 0 %
  await tab(page, 'trainings');
  await page.locator('[data-act="cancel"][data-date="2026-10-22"]').click();
  await tab(page, 'presence');
  await expect(presenceOf(page, 'Luca Beispiel')).toHaveText('0%');

  // Tim ausser Gefecht: verschwindet aus der Tabelle, erscheint im eigenen Abschnitt
  await page.locator('[data-act="out-new"]').click();
  await page.locator('select[name="pid"]').selectOption({ label: 'Tim Test' });
  await page.locator('input[name="out_from"]').fill('2026-10-01');
  await page.locator('form[data-form="out"] button[type="submit"]').click();
  await expect(page.locator('.out-card', { hasText: 'Tim Test' })).toBeVisible();
  await expect(page.locator('table.list tr', { hasText: 'Tim Test' })).toHaveCount(0);

  // Von Hand korrigieren: Max war am 22.10. nicht da (Training ist abgesagt, darum 15.10.)
  await page.locator('table.list tr', { hasText: 'Max Muster' }).click();
  await page.locator('input[data-on="att"][data-date="2026-10-15"]').uncheck();
  await expect(page.locator('.att-row', { hasText: '15.10.2026' }).locator('.badge')).toHaveText('von Hand');
  expect(errors).toEqual([]);
});

test('Aufstellung: setzen, ersetzen, speichern, definitiv, letzte übernehmen', async ({ page }) => {
  const errors = await openApp(page);
  await importFiles(page, [FX('termin-spiel.csv')]);
  await tab(page, 'lineup');
  await page.locator('[data-act="new-lineup"]').click();

  // Antippen: leere Position, dann Spieler
  for (let i = 0; i < 11; i++) {
    await page.locator(`.slot[data-idx="${i}"]`).click();
    await page.locator('.zone.pool .pcard').first().click();
  }
  await expect(page.locator('.slot.filled')).toHaveCount(11);
  const slot = page.locator('.slot[data-idx="10"]');
  const before = await slot.locator('.lbl').innerText();

  // Ersatz: Spieler auf dem Feld antippen, dann einen aus der Liste
  await slot.click();
  await page.locator('.zone.pool .pcard').first().click();
  await expect(slot.locator('.lbl')).not.toHaveText(before);

  // Auf die Bank ziehen
  await page.locator('.zone.pool .pcard').first().dragTo(page.locator('[data-drop="bench"]'));
  await expect(page.locator('.zone.bench .pcard')).toHaveCount(1);

  await page.locator('[data-act="toggle-final"]').click();
  await page.locator('[data-act="save"]').click();
  await expect(page.locator('[data-act="save"]')).toHaveText('Gespeichert');
  await page.locator('[data-act="back"]').click();
  await expect(page.locator('.final-badge')).toBeVisible();

  // Nächstes Spiel: Max hat nicht zugesagt und wird beim Übernehmen entfernt
  const others = [['9002', 'Tim Test'], ['9003', 'Luca Beispiel'], ['9004', 'Noah Probe'], ['9005', 'Elias Dummy'], ['9006', 'Jan Platzhalter'],
    ['9007', 'Ben Fiktiv'], ['9008', 'Leo Erfunden'], ['9009', 'Nico Modell'], ['9010', 'Finn Vorlage'], ['9011', 'Paul Entwurf'], ['9012', 'Jonas Skizze']];
  await importFiles(page, [csvGame('31-10-2026', others)]);
  await tab(page, 'lineup');
  const g = await page.evaluate(() => games().find(x => x.date === '2026-10-31').id);
  await page.locator('[data-on="game"]').selectOption(g);
  await page.locator('[data-act="from-prev"]').click();
  await expect(page.locator('#toast')).toContainText('Max');
  const onPitch = await page.evaluate(() => st.draft.data.slots.filter(Boolean).map(id => displayName(st.pmap.get(id))));
  expect(onPitch).not.toContain('Max Muster');
  expect(await page.evaluate(() => st.draft.data.final)).toBe(false);
  expect(errors).toEqual([]);
});

test('Übung: erstellen, Pass in den Lauf, Rotation, abspielen', async ({ page }) => {
  const errors = await openApp(page);
  await tab(page, 'exercises');
  await page.locator('[data-act="ex-new"]').click();
  await page.locator('[data-on="ex-title"]').fill('Testübung');
  for (let i = 0; i < 2; i++) await page.locator('[data-act="ex-add"][data-kind="player"][data-team="1"]').click();
  await page.locator('[data-act="ex-add"][data-kind="ball"]').click();

  // Positionen setzen (in Metern auf dem Feld)
  await page.evaluate(() => {
    const [a, b, ball] = st.ex.edit.x.data.objects;
    Object.assign(a, { x: 8, y: 34 }); Object.assign(b, { x: 20, y: 30 }); Object.assign(ball, { x: 9, y: 32.5 });
    renderView();
  });
  const clickAt = async (x, y) => {
    const p = await page.evaluate(([x, y]) => {
      const s = document.querySelector('#ex-edit-svg'); const pt = s.createSVGPoint(); pt.x = x; pt.y = y;
      const q = pt.matrixTransform(s.getScreenCTM()); return [q.x, q.y];
    }, [x, y]);
    await page.mouse.click(p[0], p[1]);
  };
  // Schritt 1: B läuft, A passt in den Lauf von B
  await page.locator('[data-act="ex-step-add"]').click();
  await page.locator('[data-act="ex-tool"][data-tool="run"]').click();
  await clickAt(20, 30); await clickAt(20, 15);
  await page.locator('[data-act="ex-tool"][data-tool="pass"]').click();
  await clickAt(8, 34); await clickAt(20, 30);
  await expect(page.locator('ul.ex-acts li')).toHaveCount(2);
  // Ball landet beim Läufer, nicht an dessen Startplatz
  const ballEnd = await page.evaluate(() => {
    const d = st.ex.edit.x.data; const sim = exSimulate(d); const ball = d.objects[2];
    return sim.states[1].get(ball.id);
  });
  expect(ballEnd.y).toBeLessThan(20);

  // Rotation: A auf den Platz von B
  await page.locator('[data-act="ex-rot-add"]').click();
  const ids = await page.evaluate(() => exPlayers(st.ex.edit.x.data).map(p => p.id));
  await page.locator(`[data-on="ex-rotmap"][data-id="${ids[0]}"]`).selectOption(ids[1]);
  await page.locator('[data-act="ex-save"]').click();
  await expect(page.locator('[data-act="ex-save"]')).toHaveText('Gespeichert');

  // Ansehen und abspielen
  await page.locator('[data-act="ex-preview"]').click();
  await page.locator('[data-act="ex-play"]').click();
  await page.clock.runFor(8000);
  await expect.poll(() => page.evaluate(() => [st.ex.view.k, st.ex.view.playing])).toEqual([2, false]);
  await page.locator('[data-act="ex-overview"]').click();
  await expect(page.locator('#ex-stage svg')).toBeVisible();
  expect(errors).toEqual([]);
});

test('Handy (390 px): Spieltag und Übungsansicht laden ohne Fehler', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  const errors = await openApp(page);
  await importFiles(page, [FX('termin-spiel.csv')]);
  await tab(page, 'lineup');
  await expect(page.locator('.matchday')).toBeVisible();
  await expect(page.locator('.md-title')).toContainText('TEST');
  const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
  expect(overflow).toBeLessThanOrEqual(1);

  await tab(page, 'exercises');
  await page.locator('[data-act="ex-new"]').click();
  await page.locator('[data-act="ex-add"][data-kind="player"][data-team="2"]').click();
  await page.locator('[data-act="ex-save"]').click();
  await page.locator('[data-act="ex-preview"]').click();
  await expect(page.locator('#ex-stage svg')).toBeVisible();
  await expect(page.locator('.ex-controls')).toBeVisible();
  expect(errors).toEqual([]);
});
