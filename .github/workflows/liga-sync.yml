// Liga-Sync: holt einmal täglich Spielplan (IFV-Kalender) und Tabelle/Resultate (Footstats)
// und schreibt sie in Supabase. Läuft als GitHub Action, ohne zusätzliche Pakete (Node 20).

const CONFIG = {
  team: 'SC Menzingen II',
  icsUrl: process.env.ICS_URL || 'https://matchcenter.ifv.ch/portaldata/1/nisrd/WebService/verein/calendar.asmx/Team?v=399&t=31577&sp=de&calName=SC%20Menzingen%20-%205.%20Liga%20II&format=ics',
  footstatsUrl: process.env.FOOTSTATS_URL || 'https://www.footstats.ch/de/leagues/ifv-5-liga/',
  group: 'Gruppe 3'
};
const UA = 'SCM2-Aufstellung/1.0 (privates Trainer-Tool, 1 Abruf pro Tag)';

/* ---------- Hilfen ---------- */
const decodeEntities = s => s
  .replace(/&nbsp;/g, ' ').replace(/&amp;/g, '&').replace(/&quot;/g, '"').replace(/&#x27;|&#39;|&apos;/g, "'")
  .replace(/&lt;/g, '<').replace(/&gt;/g, '>')
  .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(+n)).replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)));
const clean = s => decodeEntities(s).replace(/\s+/g, ' ').trim();
const pad = n => String(n).padStart(2, '0');

/* ---------- Kalender (ICS) ---------- */
export function parseIcs(text) {
  const lines = text.replace(/^\uFEFF/, '').replace(/\r\n/g, '\n').replace(/\n[ \t]/g, '').split('\n'); // Zeilen entfalten
  const out = []; let ev = null;
  const un = v => v.replace(/\\n/gi, '\n').replace(/\\,/g, ',').replace(/\\;/g, ';').replace(/\\\\/g, '\\');
  for (const line of lines) {
    if (line === 'BEGIN:VEVENT') { ev = {}; continue; }
    if (line === 'END:VEVENT') { if (ev) out.push(ev); ev = null; continue; }
    if (!ev) continue;
    const i = line.indexOf(':'); if (i < 0) continue;
    const key = line.slice(0, i).split(';')[0].toUpperCase();
    ev[key] = un(line.slice(i + 1));
  }
  return out.map(e => {
    const m = /^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})/.exec(e.DTSTART || '');
    if (!m) return null;
    const [home, away] = (e.SUMMARY || '').split(/\s+-\s+/).map(t => t.replace(/\s*\(\d+\.?\)\s*$/, '').trim());
    const desc = (e.DESCRIPTION || '').split('\n').map(s => s.trim()).filter(Boolean);
    const nr = (desc.join(' ').match(/Spielnummer\s+(\d+)/) || [])[1] || (e.UID || '').split('@')[0];
    const idx = desc.findIndex(s => /^Spielnummer/.test(s));
    const status = idx >= 0 && desc[idx + 1] && !/^https?:/.test(desc[idx + 1]) ? desc[idx + 1] : '';
    const time = `${m[4]}:${m[5]}` === '00:00' ? '' : `${m[4]}:${m[5]}:00`;
    return {
      match_no: String(nr), date: `${m[1]}-${m[2]}-${m[3]}`, time, home: home || '', away: away || '',
      venue: (e.LOCATION || '').trim(), status, competition: (desc[0] || '').replace(/\s+/g, ' ')
        + (desc[1] && !/^Spielnummer/.test(desc[1]) ? ' ' + desc[1].replace(/\s+/g, ' ') : '')
    };
  }).filter(Boolean);
}

/* ---------- Footstats (HTML → Text-Bausteine) ---------- */
export function tokens(html) {
  return html
    .replace(/<script[\s\S]*?<\/script>/gi, '').replace(/<style[\s\S]*?<\/style>/gi, '').replace(/<!--[\s\S]*?-->/g, '')
    .replace(/<[^>]+>/g, '\u0001').split('\u0001').map(clean).filter(Boolean);
}
const isInt = s => /^[+-]?\d+$/.test(s);
const SCORE = /^(\d+)\s*[-:]\s*(\d+)$/;
const DDMM = /^(\d{2})\.(\d{2})\.(?:\s+(\d{1,2}:\d{2}))?$/;
export function seasonOf(now = new Date()) { return now.getMonth() >= 6 ? now.getFullYear() : now.getFullYear() - 1; }
const isGroupHeading = (tok, group) => new RegExp(`(^|[\\s·|–-])${group.replace(/\s+/g, '\\s+')}$`).test(tok);

export function parseFootstats(html, group, now = new Date()) {
  let t = tokens(html);
  // «4», «-», «1» zu «4-1» zusammenfassen
  const merged = [];
  for (let i = 0; i < t.length; i++) {
    if (isInt(t[i]) && (t[i + 1] === '-' || t[i + 1] === ':') && isInt(t[i + 2])) { merged.push(`${t[i]}${t[i + 1]}${t[i + 2]}`); i += 2; }
    else merged.push(t[i]);
  }
  t = merged;
  // Jede Stelle mit dem Gruppennamen probieren (Übersicht, Navigation, Überschrift); die erste mit Tabelle gewinnt.
  for (let i = 0; i < t.length; i++) {
    if (!isGroupHeading(t[i], group)) continue;
    const r = parseGroupAt(t, i, group, now);
    if (r.table.length) return r;
  }
  throw new Error(`Footstats: Tabelle von «${group}» nicht gefunden`);
}

function parseGroupAt(t, start, group, now) {
  let end = t.length;
  for (let i = start + 1; i < t.length; i++) {
    if ((/Gruppe \d+$/.test(t[i]) && !isGroupHeading(t[i], group)) || /^Beste Torschützen/.test(t[i])) { end = i; break; }
  }
  const seg = t.slice(start, end);
  const iRes = seg.indexOf('Letzte Ergebnisse'), iNext = seg.indexOf('Nächste Spiele');
  const tableSeg = seg.slice(0, iRes > 0 ? iRes : seg.length);

  // Tabelle. Neues Format: Rang, Team, Sp, S, U, N, «T-GT», Pkt
  //          Altes Format: Rang, Team, Sp, S, U, N, T, GT, Diff, Pkt, (Form)
  const table = [];
  for (let i = 0; i < tableSeg.length - 6; i++) {
    const r = tableSeg;
    const rankOk = isInt(r[i]) && (table.length ? +r[i] > table[table.length - 1].rank : +r[i] === 1);
    if (!rankOk) continue;
    for (const names of [1, 2]) {
      if (r.slice(i + 1, i + 1 + names).some(x => !x || isInt(x) || SCORE.test(x))) continue;
      const n0 = i + 1 + names;
      const team = r.slice(i + 1, n0).sort((a, b) => b.length - a.length)[0];
      let row = null, next = 0;
      const g = SCORE.exec(r[n0 + 4] || '');
      if (r.slice(n0, n0 + 4).every(isInt) && g && isInt(r[n0 + 5] || '')) {
        row = { rank: +r[i], team, sp: +r[n0], s: +r[n0 + 1], u: +r[n0 + 2], n: +r[n0 + 3], t: +g[1], gt: +g[2], pkt: +r[n0 + 5], form: '' };
        next = n0 + 6;
      } else if (r.slice(n0, n0 + 8).length === 8 && r.slice(n0, n0 + 8).every(isInt)) {
        row = { rank: +r[i], team, sp: +r[n0], s: +r[n0 + 1], u: +r[n0 + 2], n: +r[n0 + 3], t: +r[n0 + 4], gt: +r[n0 + 5], pkt: +r[n0 + 7], form: '' };
        next = n0 + 8;
        while (next < r.length && /^[WDL]+$/.test(r[next]) && row.form.length < 10) { row.form += r[next]; next++; }
      }
      if (row) { row.diff = row.t - row.gt; table.push(row); i = next - 1; break; }
    }
  }

  const season0 = seasonOf(now);
  const toIso = (dd, mm) => `${+mm >= 7 ? season0 : season0 + 1}-${pad(+mm)}-${pad(+dd)}`;
  const isName = x => !!x && !isInt(x) && !SCORE.test(x) && !DDMM.test(x) && x !== 'vs' && x.length > 1;

  // Letzte Ergebnisse: [Datum] Heim Tore Gast
  const results = [];
  if (iRes > 0) {
    const r = seg.slice(iRes + 1, iNext > iRes ? iNext : seg.length);
    for (let k = 1; k < r.length - 1; k++) {
      const m = SCORE.exec(r[k]);
      if (!m || !isName(r[k - 1]) || !isName(r[k + 1])) continue;
      const d = DDMM.exec(r[k - 2] || '');
      results.push({ date: d ? toIso(d[1], d[2]) : null, home: r[k - 1], away: r[k + 1], home_goals: +m[1], away_goals: +m[2] });
    }
  }
  // Nächste Spiele: Heim «TT.MM. HH:MM» Gast   (alt: Datum Heim vs Gast)
  const schedule = [];
  if (iNext > 0) {
    const r = seg.slice(iNext + 1);
    for (let k = 0; k < r.length; k++) {
      const d = DDMM.exec(r[k]);
      if (!d) continue;
      if (isName(r[k - 1]) && isName(r[k + 1])) schedule.push({ date: toIso(d[1], d[2]), time: d[3] || '', home: r[k - 1], away: r[k + 1] });
      else if (isName(r[k + 1]) && r[k + 2] === 'vs' && isName(r[k + 3])) schedule.push({ date: toIso(d[1], d[2]), time: '', home: r[k + 1], away: r[k + 3] });
    }
  }
  return { table, results, schedule };
}

/* ---------- Supabase REST ---------- */
function sb() {
  const branch = process.env.GITHUB_REF_NAME || '';
  const live = branch === 'main';
  const url = (live ? process.env.SUPABASE_URL : process.env.SUPABASE_URL_TEST || '').trim().replace(/\/+$/, '');
  const key = (live ? process.env.SUPABASE_SERVICE_KEY : process.env.SUPABASE_SERVICE_KEY_TEST || '').trim();
  if (!url || !key) throw new Error(`Supabase-Secrets für ${live ? 'live' : 'test'} fehlen (Branch ${branch || '?'}).`);
  const headers = { apikey: key, 'Content-Type': 'application/json' };
  if (key.startsWith('eyJ')) headers.Authorization = `Bearer ${key}`;
  const call = async (method, path, body, prefer) => {
    const res = await fetch(`${url}/rest/v1/${path}`, { method, headers: { ...headers, ...(prefer ? { Prefer: prefer } : {}) }, body: body ? JSON.stringify(body) : undefined });
    if (!res.ok) throw new Error(`Supabase ${method} ${path.split('?')[0]}: ${res.status} ${await res.text()}`);
  };
  const read = async path => {
    const res = await fetch(`${url}/rest/v1/${path}`, { headers });
    if (!res.ok) throw new Error(`Supabase GET ${path.split('?')[0]}: ${res.status} ${await res.text()}`);
    return res.json();
  };
  return {
    target: live ? 'live' : 'test',
    read,
    upsert: (table, rows, onConflict) => rows.length ? call('POST', `${table}?on_conflict=${onConflict}`, rows, 'resolution=merge-duplicates') : null,
    insert: (table, row) => call('POST', table, row),
    del: (table, query) => call('DELETE', `${table}?${query}`)
  };
}

async function get(url, tries = 3) {
  for (let a = 1; ; a++) {
    try {
      const res = await fetch(url, { headers: { 'User-Agent': UA, Accept: 'text/html,text/calendar,*/*' } });
      if (!res.ok) throw new Error(`${new URL(url).host}: HTTP ${res.status}`);
      return await res.text();
    } catch (e) {
      if (a >= tries) throw e;
      await new Promise(r => setTimeout(r, +(process.env.RETRY_MS || 30000))); // warten, dann nochmals
    }
  }
}

const norm = s => String(s || '').toLowerCase().replace(/\s+/g, ' ').trim();
const pairKey = (h, a) => `${norm(h)}|${norm(a)}`;
// Formkurve aus den gesammelten Resultaten (älteste links), max. 5
function formFor(team, results) {
  return results.filter(r => norm(r.home) === norm(team) || norm(r.away) === norm(team))
    .sort((a, b) => a.date.localeCompare(b.date)).slice(-5)
    .map(r => { const h = norm(r.home) === norm(team); const f = h ? r.home_goals : r.away_goals, g = h ? r.away_goals : r.home_goals; return f > g ? 'W' : f < g ? 'L' : 'D'; }).join('');
}

async function main() {
  const db = sb();
  const msgs = []; let fails = 0;
  const now = new Date();
  const season = String(seasonOf(now));
  const today = now.toISOString().slice(0, 10);
  try {
    const fx = parseIcs(await get(CONFIG.icsUrl));
    await db.upsert('fixtures', fx.map(f => ({ ...f, updated_at: now.toISOString() })), 'match_no');
    msgs.push(`Spielplan: ${fx.length} Spiele`);
  } catch (e) { fails++; msgs.push(`Spielplan-Fehler: ${e.message}`); }
  try {
    let html = '';
    let parsed;
    try {
      html = await get(CONFIG.footstatsUrl);
      parsed = parseFootstats(html, CONFIG.group, now);
    } catch (e) {
      if (html) { const fs = await import('node:fs'); fs.mkdirSync('debug', { recursive: true }); fs.writeFileSync('debug/footstats.html', html); }
      throw e;
    }
    const { table, results, schedule } = parsed;
    if (table.length < 4) throw new Error(`Tabelle nicht erkannt (${table.length} Zeilen)`);

    // Termine der Gruppe merken (daraus kommt später das Datum der Resultate)
    await db.upsert('group_schedule', schedule.map(x => ({ ...x, season })), 'season,home,away');
    const sched = await db.read(`group_schedule?season=eq.${season}&select=home,away,date`);
    const ours = await db.read(`fixtures?select=home,away,date&date=gte.${season}-07-01`);
    const existing = await db.read(`results?season=eq.${season}&select=home,away,date,date_approx,home_goals,away_goals`);
    const known = new Map();
    for (const x of [...ours, ...sched]) known.set(pairKey(x.home, x.away), x.date);
    const ex = new Map(existing.map(x => [pairKey(x.home, x.away), x]));
    const rows = results.map(r => {
      const k = pairKey(r.home, r.away);
      const old = ex.get(k);
      const exact = r.date || known.get(k) || (old && !old.date_approx ? old.date : null);
      return { season, home: r.home, away: r.away, home_goals: r.home_goals, away_goals: r.away_goals, source: 'footstats',
        date: exact || old?.date || today, date_approx: !exact };
    });
    await db.upsert('results', rows, 'season,home,away');

    // Formkurve aus den gesammelten Resultaten, falls Footstats keine liefert
    const all = [...existing.filter(x => !rows.some(r => pairKey(r.home, r.away) === pairKey(x.home, x.away))), ...rows];
    for (const row of table) if (!row.form) row.form = formFor(row.team, all);
    await db.upsert('league_table', [{ group_name: CONFIG.group, rows: table, fetched_at: now.toISOString() }], 'group_name');
    msgs.push(`Tabelle: ${table.length} Teams, Resultate: ${results.length}, Termine: ${schedule.length}`);
  } catch (e) { fails++; msgs.push(`Footstats-Fehler: ${e.message}`); }
  const message = msgs.join(' · ');
  console.log(`[${db.target}] ${message}`);
  await db.insert('sync_log', { ok: fails === 0, message });
  await db.del('sync_log', `ran_at=lt.${new Date(Date.now() - 60 * 864e5).toISOString()}`);
  if (fails === 2) process.exitCode = 1;                        // beides kaputt: Lauf schlägt fehl
  else if (fails === 1) console.log(`::warning::${message}`);   // ein Teil kaputt: nur Warnung
}

if (import.meta.url === `file://${process.argv[1]}`) main().catch(e => { console.error(e); process.exit(1); });
