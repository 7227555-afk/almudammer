/* المضمّر: تحويل بيانات التطبيق إلى سطور القاعدة والعكس، ودمج التعديلات. بدون واجهة وبدون شبكة. */
(function (root) {
'use strict';
const KEEP_DAYS = 60;
const hash = s => { let a = 0xdeadbeef, b = 0x41c6ce57; for (let i = 0; i < s.length; i++) { const c = s.charCodeAt(i); a = Math.imul(a ^ c, 2654435761); b = Math.imul(b ^ c, 1597334677); }
  a = Math.imul(a ^ a >>> 16, 2246822507) ^ Math.imul(b ^ b >>> 13, 3266489909); b = Math.imul(b ^ b >>> 16, 2246822507) ^ Math.imul(a ^ a >>> 13, 3266489909);
  return (b >>> 0).toString(36) + (a >>> 0).toString(36); };
const pid = d => d ? 'p' + hash(d) + d.length.toString(36) : '';
const canon = v => Array.isArray(v) ? '[' + v.map(canon).join() + ']' : v && typeof v === 'object' ? '{' + Object.keys(v).sort().map(k => JSON.stringify(k) + ':' + canon(v[k])).join() + '}' : JSON.stringify(v ?? null);
const same = (a, b) => canon(a) === canon(b);
const str = x => x == null ? '' : String(x), num = (x, d = 0) => { const n = Number(x); return Number.isFinite(n) ? n : d; }, orNull = x => x || null;
const strs = a => Array.isArray(a) ? a.filter(x => typeof x === 'string') : [];
const plain = o => o && typeof o === 'object' && !Array.isArray(o) ? o : {};
const since = () => { const d = new Date(); d.setDate(d.getDate() - KEEP_DAYS); return d.toISOString().slice(0, 10); };

/* جداول الأقسام: سطورها تنحفظ في S.x[الجدول][الرقم] مثل ما هي. الأنواع:
   s نص، d تاريخ، n رقم، N رقم أو فاضي، b نعم/لا، i قائمة أرقام سجلات، p صور، w أيام الأسبوع */
const GEN = {
  training_programs: { name: 's', camel_ids: 'i', age_class: 's', level: 's', start_on: 'd', end_on: 'd', days: 'w', status: 's', note: 's' },
  training_sessions: { camel_id: 's', done_on: 'd', type: 's', km: 'N', seconds: 'N', effort: 'N', performance: 'N', fatigue: 'b', rest_until: 'd', trainer: 's', program_id: '?', note: 's' },
  camel_measures: { camel_id: 's', measured_on: 'd', height_cm: 'N', girth_cm: 'N', length_cm: 'N', note: 's' },
  medical_records: { camel_id: 's', kind: 's', on_date: 'd', title: 's', body: 's', status: 's', follow_on: 'd', doctor: 's', photo_ids: 'p' },
  medications: { camel_id: 's', name: 's', dose: 's', route: 's', times: 'n', days: 'n', start_on: 'd', doctor: 's', note: 's', withdraw_until: 'd', withdraw_source: 's' },
  medication_logs: { medication_id: 's', log_date: 'd', at_time: 's', worker_id: 's' },
  worker_files: { phone: 's', job: 's', start_on: 'd', note: 's' },
  worker_pay: { salary: 'n' },
  attendance: { worker_id: 's', on_date: 'd', status: 's', at_in: 's', at_out: 's', note: 's' },
  inventory_items: { name: 's', category: 's', unit: 's', quantity: 'n', low_at: 'N', expires_on: 'd', price: 'n', note: 's', archived: 'b' },
  inventory_moves: { item_id: 's', moved_on: 'd', kind: 's', qty: 'n', cost: 'N', camel_id: '?', note: 's' },
  expenses: { kind: 's', spent_on: 'd', category: 's', amount: 'n', party: 's', worker_id: 's', camel_id: '?', note: 's' }
};
const GENS = Object.keys(GEN), blankX = () => Object.fromEntries(GENS.map(t => [t, {}]));
const date = v => /^\d{4}-\d\d-\d\d$/.test(v) ? v : null;
const typed = { s: str, '?': orNull, d: v => date(v), n: v => num(v), N: v => v == null || v === '' ? null : num(v, null), b: v => v === true, i: strs, p: strs,
  w: v => Object.fromEntries(Object.entries(plain(v)).filter(([k, x]) => /^([0-6]|[dp]([1-9]|1[0-4]))$/.test(k) && x && typeof x === 'object').map(([k, x]) => [k, { t: str(x.t), km: num(x.km) || null, min: num(x.min) || null }])) };

/* ترتيب الجداول مهم: الأصل قبل اللي يعتمد عليه. cols = أعمدة التطبيق */
const TABLES = [
  ['farms', ['name', 'place', 'emirate']],
  ['farm_settings', ['value']],
  ['workers', ['name', 'active']],
  ['photos', ['data']],
  ['camels', ['name', 'sex', 'age_class', 'coat', 'chip', 'born', 'breed', 'father', 'mother', 'trainer', 'next_vaccine', 'photo_id', 'photo_ids', 'tag', 'owner_name', 'level']],
  ['camel_weights', ['camel_id', 'weighed_on', 'kg']],
  ['camel_notes', ['camel_id', 'noted_on', 'body']],
  ['races', ['camel_id', 'race_date', 'track', 'event', 'period', 'heat', 'km', 'result_time', 'position', 'prep_start', 'photo_id', 'season', 'trainer', 'prize', 'note']],
  ['health_reports', ['camel_id', 'kind', 'report_date', 'vals', 'fecal', 'status', 'decided_on', 'vet_ref', 'photo_id']],
  ['treatments', ['camel_id', 'approved_on', 'name', 'dose', 'times', 'days', 'note', 'route', 'withdraw_until', 'withdraw_source']],
  ['treatment_logs', ['treatment_id', 'log_date', 'at_time', 'worker_id']],
  ['treatment_assignments', ['worker_id']],
  ['tasks', ['type', 'worker_id', 'all_camels', 'camel_ids', 'task_date', 'at_time', 'repeat', 'note']],
  ['task_logs', ['kind', 'ref', 'log_date', 'item', 'at_time', 'worker_id']],
  ['week_schedules', ['days', 'worker_id']],
  ['feeding_plans', ['meals']],
  ['feeding_logs', ['camel_id', 'log_date', 'am', 'noon', 'pm', 'water', 'worker_id']],
  ...GENS.map(t => [t, Object.keys(GEN[t])])
];
const COLS = Object.fromEntries(TABLES), NAMES = TABLES.map(t => t[0]);
const emptyRows = () => Object.fromEntries(NAMES.map(t => [t, {}]));

function toRows(S, farmId) {
  const R = emptyRows(), from = since(), put = (t, id, o) => { R[t][id] = { id, ...o }; };
  const photo = d => { const id = pid(d); if (id) R.photos[id] = { id, data: d }; return id; };
  const nth = {}, uniq = k => { nth[k] = (nth[k] || 0) + 1; return k + '|' + nth[k]; };
  put('farms', farmId, { name: str(S.farm.name), place: str(S.farm.place), emirate: str(S.farm.em) });
  for (const k of ['types', 'prep', 'prepDays', 'plan', 'foods', 'mt']) if (k !== 'mt' || S.mt && Object.values(S.mt).some(Boolean)) put('farm_settings', k, { value: S[k] });
  for (const w of S.workers) put('workers', w.id, { name: w.name, active: true });
  for (const w of S.gone || []) if (!R.workers[w.id]) put('workers', w.id, { name: w.name, active: false }); /* طلع من العزبة وسجله باقي */
  const has = {};
  for (const c of S.camels) {
    has[c.id] = 1;
    put('camels', c.id, { name: str(c.name), sex: str(c.sex), age_class: str(c.age), coat: str(c.coat), chip: str(c.chip), born: orNull(c.born), breed: str(c.breed), father: str(c.father), mother: str(c.mother), trainer: str(c.trainer), next_vaccine: orNull(c.vax), photo_id: photo(c.photo), photo_ids: (c.pics || []).map(photo), tag: str(c.tag), owner_name: str(c.own), level: str(c.lvl) });
    for (const [d, kg] of c.weight) put('camel_weights', uniq(`${c.id}|${d}|${kg}`), { camel_id: c.id, weighed_on: d, kg: num(kg) });
    for (const [d, t] of c.notes) put('camel_notes', uniq(`${c.id}|${d}|${hash(str(t))}`), { camel_id: c.id, noted_on: d, body: str(t) });
  }
  const races = {};
  for (const r of S.races) if (has[r.c]) { races[r.id] = 1; put('races', r.id, { camel_id: r.c, race_date: r.date, track: str(r.track), event: str(r.ev), period: str(r.per), heat: str(r.heat), km: num(r.km), result_time: str(r.time), position: str(r.pos), prep_start: orNull(r.start), photo_id: photo(r.pic), season: str(r.sea), trainer: str(r.tr), prize: num(r.prize), note: str(r.note) }); }
  const reps = {}, treated = {};
  for (const r of S.reports) if (has[r.c]) {
    reps[r.id] = 1;
    if (!r.stub) put('health_reports', r.id, { camel_id: r.c, kind: r.kind, report_date: r.date, vals: r.vals, fecal: str(r.fecal), status: r.st, decided_on: orNull(r.ok), vet_ref: str(r.vet), photo_id: photo(r.img) });
    if (r.st === 'approved' && r.treat) { treated[r.id] = 1; put('treatments', r.id, { camel_id: r.c, approved_on: r.ok, name: str(r.treat.name), dose: str(r.treat.dose), times: num(r.treat.times, 1), days: num(r.treat.days, 1), note: str(r.treat.note), route: str(r.treat.route), withdraw_until: date(r.treat.wd), withdraw_source: str(r.treat.ws) }); }
  }
  for (const l of S.logs) if (treated[l.r]) put('treatment_logs', uniq(`${l.r}|${l.d}|${l.h}`), { treatment_id: l.r, log_date: l.d, at_time: str(l.h), worker_id: str(l.w) });
  for (const k in S.assign) if (reps[k] && S.assign[k]) put('treatment_assignments', k, { worker_id: S.assign[k] });
  const logs = (kind, ref, d, x) => { if (kind !== 'task' && d < from) return; for (const i in x) if (x[i]) put('task_logs', `${kind}|${ref}|${d}|${hash(i)}`, { kind, ref, log_date: d, item: i, at_time: str(x[i].h), worker_id: str(x[i].w) }); };
  for (const t of S.tasks) {
    put('tasks', t.id, { type: str(t.type), worker_id: str(t.w), all_camels: t.c === 'all', camel_ids: t.c === 'all' ? [] : t.c, task_date: t.date, at_time: str(t.time), repeat: t.rep === 'daily' ? 'daily' : 'once', note: str(t.note) });
    for (const d in t.done) logs('task', t.id, d, t.done[d]);
  }
  for (const k in S.wdone) { const i = k.indexOf('|'); logs('week', k.slice(i + 1), k.slice(0, i), S.wdone[k]); }
  for (const k in S.pdone) { const i = k.indexOf('|'), r = k.slice(i + 1); if (races[r]) logs('race', r, k.slice(0, i), S.pdone[k]); }
  for (const a of new Set([...Object.keys(S.week), ...Object.keys(S.weekW)])) put('week_schedules', a, { days: S.week[a] || {}, worker_id: str(S.weekW[a]) });
  for (const k in S.diet) put('feeding_plans', k, { meals: S.diet[k] });
  for (const d in S.fl) if (d >= from) for (const c in S.fl[d]) { const f = S.fl[d][c]; if (has[c] && (f.am || f.no || f.pm || f.w != null)) put('feeding_logs', `${d}|${c}`, { camel_id: c, log_date: d, am: str(f.am), noon: str(f.no), pm: str(f.pm), water: f.w == null ? null : num(f.w), worker_id: str(f.by) }); }
  /* الأقسام. السجل اللي انحذف أصله ما ينرفع */
  const X = S.x || {}, wk = new Set(Object.keys(R.workers)), ok = {
    training_sessions: o => has[o.camel_id], camel_measures: o => has[o.camel_id], medical_records: o => has[o.camel_id], medications: o => has[o.camel_id], medication_logs: o => R.medications[o.medication_id],
    worker_files: (o, id) => wk.has(id), worker_pay: (o, id) => wk.has(id), attendance: o => wk.has(o.worker_id), inventory_moves: o => R.inventory_items[o.item_id] };
  for (const t of GENS) for (const id in X[t] || {}) {
    const v = X[t][id]; if (ok[t] && !ok[t](v, id)) continue;
    const o = Object.fromEntries(Object.entries(GEN[t]).map(([c, k]) => [c, k === 'p' ? (v.pics || []).map(photo) : typed[k](v[c])]));
    if ('camel_id' in o && GEN[t].camel_id === '?' && !has[o.camel_id]) o.camel_id = null;
    if (t === 'training_sessions' && !R.training_programs[o.program_id]) o.program_id = null;
    if (o.camel_ids) o.camel_ids = o.camel_ids.filter(c => has[c]);
    put(t, id, o);
  }
  return R;
}

/* أي شي جاي من الشبكة ينفحص نوعه هني، عشان ما ينزرع كود في الصفحة عن طريق رقم */
function clean(t, r) {
  const o = { id: str(r.id) };
  for (const c of COLS[t]) if (c in r) o[c] = r[c];
  if (r.created_at) o._at = str(r.created_at);
  if (GEN[t]) { for (const c in GEN[t]) if (c in r) o[c] = typed[GEN[t][c]](r[c]); return o; }
  if (t === 'workers') o.active = r.active !== false;
  if (t === 'races') { o.km = num(r.km); if ('prize' in r) o.prize = num(r.prize); }
  if (t === 'camel_weights') o.kg = num(r.kg);
  if (t === 'camels') o.photo_ids = strs(r.photo_ids);
  if (t === 'feeding_logs') o.water = r.water == null ? null : num(r.water);
  if (t === 'treatments') { o.times = num(r.times, 1); o.days = num(r.days, 1); }
  if (t === 'tasks') o.camel_ids = strs(r.camel_ids);
  if (t === 'week_schedules') o.days = Object.fromEntries(Object.entries(plain(r.days)).filter(([k, v]) => /^[0-6]$/.test(k) && typeof v === 'string'));
  if (t === 'health_reports') o.vals = (Array.isArray(r.vals) ? r.vals : []).map(plain).map(v => ({ ...(v.k ? { k: str(v.k) } : {}), n: str(v.n), v: num(v.v), u: str(v.u), lo: num(v.lo), hi: num(v.hi) }));
  if (t === 'feeding_plans') o.meals = Object.fromEntries(['am', 'no', 'pm'].filter(m => plain(r.meals)[m]).map(m => [m, Object.fromEntries(Object.entries(plain(r.meals[m])).map(([f, a]) => [f, [num(a?.[0]), str(a?.[1])]]))]));
  if (t === 'farm_settings') {
    const v = r.value;
    if (o.id === 'prepDays') o.value = num(v, 4);
    else if (o.id === 'plan') { const p = plain(v); o.value = { t: num(p.t, 7), q: num(p.q, 4), g: [num(p.g?.[0], 4), num(p.g?.[1], 6)], r: num(p.r, 4), km: Object.fromEntries(Object.entries(plain(p.km)).map(([a, x]) => [a, [str(x?.[0]), str(x?.[1])]])) }; }
    else if (o.id === 'mt') { const p = plain(v); o.value = Object.fromEntries(['am', 'no', 'pm'].map(k => [k, /^\d\d:\d\d$/.test(p[k]) ? p[k] : ''])); }
    else o.value = strs(v);
  }
  return o;
}

/* blank: هيكل فاضي من التطبيق. photos: الصور المحملة. vets: أعضاء العزبة البيطريين */
function fromRows(R, { blank, photos = {}, vets = [], chat = {} }) {
  const S = blank, L = t => Object.values(R[t]), img = id => id && (R.photos[id]?.data || photos[id]) || '', at = (d, a) => (x, y) => x[d].localeCompare(y[d]) || (x._at || '~').localeCompare(y._at || '~') || x.id.localeCompare(y.id);
  const f = L('farms')[0]; if (f) S.farm = { name: f.name, place: f.place, em: f.emirate };
  S.mt = { am: '', no: '', pm: '' }; for (const s of L('farm_settings')) S[s.id] = s.value;
  S.gone = L('workers').filter(w => w.active === false).map(w => ({ id: w.id, name: w.name }));
  S.workers = L('workers').filter(w => w.active !== false).map(w => ({ id: w.id, name: w.name })).sort((a, b) => a.name.localeCompare(b.name, 'ar'));
  S.camels = L('camels').map(c => ({ id: c.id, name: c.name, sex: c.sex, age: c.age_class, coat: c.coat, chip: c.chip, born: c.born || '', breed: c.breed, father: c.father, mother: c.mother, trainer: c.trainer, weight: [], vax: c.next_vaccine || '', notes: [], photo: img(c.photo_id), pics: c.photo_ids.map(img).filter(Boolean), tag: c.tag || '', own: c.owner_name || '', lvl: c.level || '', _at: c._at })).sort((a, b) => (a._at || '~').localeCompare(b._at || '~') || a.name.localeCompare(b.name, 'ar'));
  S.camels.forEach(c => delete c._at);
  const C = Object.fromEntries(S.camels.map(c => [c.id, c]));
  for (const w of L('camel_weights').sort(at('weighed_on'))) C[w.camel_id]?.weight.push([w.weighed_on, w.kg]);
  for (const n of L('camel_notes').sort(at('noted_on')).reverse()) C[n.camel_id]?.notes.push([n.noted_on, n.body]);
  S.races = L('races').map(r => ({ id: r.id, c: r.camel_id, date: r.race_date, track: r.track, ev: r.event, per: r.period, heat: r.heat, km: r.km, time: r.result_time, pos: r.position, start: r.prep_start || '', pic: img(r.photo_id), sea: r.season || '', tr: r.trainer || '', prize: r.prize || 0, note: r.note || '' }));
  const tr = { ...R.treatments }, treat = t => ({ name: t.name, dose: t.dose, times: t.times, days: t.days, note: t.note, route: t.route || '', wd: t.withdraw_until || '', ws: t.withdraw_source || '' });
  S.reports = L('health_reports').sort(at('report_date')).map(r => { const t = tr[r.id]; delete tr[r.id]; return { id: r.id, c: r.camel_id, vet: r.vet_ref, kind: r.kind, date: r.report_date, vals: r.vals.map(v => ({ ...v })), fecal: r.fecal, st: r.status, ok: t?.approved_on || r.decided_on || '', img: img(r.photo_id), treat: t ? treat(t) : null }; });
  /* العامل يشوف العلاج بدون الفحص */
  for (const t of Object.values(tr)) S.reports.push({ id: t.id, stub: 1, c: t.camel_id, vet: '', kind: 'comp', date: t.approved_on, vals: [], st: 'approved', ok: t.approved_on, img: '', treat: treat(t) });
  S.logs = L('treatment_logs').sort((a, b) => (a.log_date + a.at_time).localeCompare(b.log_date + b.at_time)).map(l => ({ r: l.treatment_id, w: l.worker_id, d: l.log_date, h: l.at_time }));
  S.assign = Object.fromEntries(L('treatment_assignments').map(a => [a.id, a.worker_id]));
  S.tasks = L('tasks').map(t => ({ id: t.id, type: t.type, w: t.worker_id, c: t.all_camels ? 'all' : t.camel_ids, date: t.task_date, rep: t.repeat, time: t.at_time, note: t.note, done: {} }));
  const T = Object.fromEntries(S.tasks.map(t => [t.id, t])); S.wdone = {}; S.pdone = {};
  for (const l of L('task_logs')) { const v = { h: l.at_time, w: l.worker_id }, k = `${l.log_date}|${l.ref}`; if (l.kind === 'task') { if (T[l.ref]) (T[l.ref].done[l.log_date] ??= {})[l.item] = v; } else ((l.kind === 'week' ? S.wdone : S.pdone)[k] ??= {})[l.item] = v; }
  S.week = {}; S.weekW = {}; for (const w of L('week_schedules')) { S.week[w.id] = { ...w.days }; if (w.worker_id) S.weekW[w.id] = w.worker_id; }
  S.diet = Object.fromEntries(L('feeding_plans').map(p => [p.id, structuredClone(p.meals)]));
  S.fl = {}; for (const l of L('feeding_logs')) { const o = (S.fl[l.log_date] ??= {})[l.camel_id] = {}; if (l.am) o.am = l.am; if (l.noon) o.no = l.noon; if (l.pm) o.pm = l.pm; if (l.water != null) o.w = l.water; if (l.worker_id) o.by = l.worker_id; }
  S.vets = vets.map(v => ({ id: v.id, name: v.name || 'بيطري', lic: '', code: '', em: '', area: '', ok: false, show: false }));
  S.links = vets.filter(v => v.active).map(v => ({ vet: v.id, st: 'active' }));
  S.x = blankX(); for (const t of GENS) for (const o of L(t)) { const { _at, id, ...v } = o; if (v.photo_ids) { v.pics = v.photo_ids.map(img).filter(Boolean); delete v.photo_ids; } S.x[t][o.id] = v; }
  S.chat = chat;
  return S;
}

/* الفرق بين نسختين: [{t, id, op:'put'|'del', row, cols}] */
function diff(A, B) {
  const out = [];
  for (const t of NAMES) {
    for (const id in B[t]) { const a = A[t][id], b = B[t][id]; if (!a) out.push({ t, id, op: 'put', row: b, cols: COLS[t], isNew: true }); else if (t !== 'photos') { const cols = COLS[t].filter(c => !same(a[c], b[c])); if (cols.length) out.push({ t, id, op: 'put', row: b, cols }); } }
    for (const id in A[t]) if (!B[t][id] && t !== 'farms') out.push({ t, id, op: 'del' });
  }
  return out;
}
function apply(R, changes) {
  const O = Object.fromEntries(NAMES.map(t => [t, { ...R[t] }]));
  for (const c of changes) if (c.op === 'del') delete O[c.t][c.id]; else if (O[c.t][c.id]) O[c.t][c.id] = { ...O[c.t][c.id], ...Object.fromEntries(c.cols.map(k => [k, c.row[k]])) }; else if (c.isNew) O[c.t][c.id] = c.row;
  return O;
}
/* يحول تعديلات الجهاز إلى أوامر، بعد مقارنتها باللي صار في القاعدة. was = آخر نسخة شفناها منها */
function plan(changes, was, now) {
  const ins = [], upd = [], del = [], lost = [];
  for (const c of changes) {
    const r = now[c.t][c.id];
    if (c.op === 'del') { if (!r) continue; const w = was[c.t][c.id]; if (w && !COLS[c.t].every(k => same(w[k], r[k]))) lost.push(c); else del.push(c); }
    else if (r) { if (c.t === 'photos') continue; const cols = c.cols.filter(k => !same(r[k], c.row[k])); if (cols.length) upd.push({ ...c, cols }); }
    else if (was[c.t][c.id]) lost.push(c);
    else ins.push(c);
  }
  return { ins, upd, del, lost };
}
/* رفع بيانات الجهاز لعزبة يديدة: اعتمادات التجربة ما تنتقل، لأن الاعتماد للبيطري بحسابه */
function forUpload(S) {
  const o = structuredClone(S); o.logs = []; o.assign = {}; o.links = []; o.chat = {};
  for (const r of o.reports) { if (r.st === 'approved') r.st = 'pending'; else if (r.st === 'clear') r.st = 'old'; r.ok = ''; r.treat = null; r.vet = ''; }
  if (o.x) { o.x.medications = {}; o.x.medication_logs = {}; for (const m of Object.values(o.x.medical_records)) if (['diagnosis', 'surgery', 'clearance'].includes(m.kind)) { m.kind = 'other'; m.status = 'closed'; } }
  return o;
}
/* نسخة محفوظة من إصدار أقدم: نكمل الجداول والأعمدة اللي ما كانت موجودة، عشان ما تنحسب تعديل */
function migrate(R, local) { const O = emptyRows(); for (const t of NAMES) for (const id in R?.[t] || {}) { const a = R[t][id], b = local[t][id] || {}; O[t][id] = { ...Object.fromEntries(COLS[t].filter(c => !(c in a) && c in b).map(c => [c, b[c]])), ...a }; } return O; }
const api = { GEN, GENS, blankX, migrate, TABLES, COLS, NAMES, KEEP_DAYS, emptyRows, toRows, fromRows, clean, diff, apply, plan, forUpload, since, pid, same };
if (typeof module !== 'undefined') module.exports = api; else root.ALM_MODEL = api;
})(typeof window === 'undefined' ? globalThis : window);
