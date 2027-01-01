/* المضمّر: الحساب والمزامنة. يكلم Supabase ويحفظ نسخة في الجهاز للعمل بدون إنترنت. بدون واجهة. */
(function (root) {
'use strict';
const M = root.ALM_MODEL;
/* تخزين الجهاز */
const DB = new Promise((ok, no) => { try { const q = indexedDB.open('almudammer', 1); q.onupgradeneeded = () => q.result.createObjectStore('kv'); q.onsuccess = () => ok(q.result); q.onerror = () => no(q.error); } catch (e) { no(e); } });
DB.catch(() => {});
const tx = async (mode, f) => { const d = await DB; return new Promise((ok, no) => { const t = d.transaction('kv', mode), r = f(t.objectStore('kv')); t.oncomplete = () => ok(r.result); t.onerror = t.onabort = () => no(t.error); }); };
const get = k => tx('readonly', s => s.get(k)).catch(() => undefined), put = (k, v) => tx('readwrite', s => s.put(v, k)), drop = k => tx('readwrite', s => s.delete(k)).catch(() => {});

const offline = e => e && (e.name === 'TypeError' || /fetch|network|load failed|timeout|aborted/i.test(e.message || '') || e.status === 0 || e.status >= 500 || e.code === 'PGRST301' && /expired/i.test(e.message));
const need = r => { if (r.error) throw Object.assign(new Error(r.error.message), { code: r.error.code, status: r.status || r.error.status, name: r.error.name }); return r.data; };
const chunks = (a, n) => Array.from({ length: Math.ceil(a.length / n) }, (_, i) => a.slice(i * n, i * n + n));

class Cloud {
  constructor(cfg, hooks) { this.h = hooks; this.sb = root.supabase.createClient(cfg.url, cfg.key, { auth: { storageKey: 'almudammer-auth' } }); this.state = 'idle'; this.pending = 0; }
  async user() { const { data } = await this.sb.auth.getSession(); return data.session?.user || null; }
  async rpc(n, a) { return need(await this.sb.rpc(n, a)); }
  async farms() { const u = await this.user(); return need(await this.sb.from('farm_members').select('farm_id, role_id, farms(name)').eq('user_id', u.id).eq('status', 'active')).map(x => ({ id: x.farm_id, role: x.role_id, name: x.farms?.name || '' })); }
  async perms() { return need(await this.sb.rpc('my_permissions', { p_farm: this.farm.id })).map(x => typeof x === 'string' ? x : x.my_permissions); }
  async members(farm) { return need(await this.sb.from('farm_members').select('user_id, role_id, status, joined_at, users(full_name)').eq('farm_id', farm).order('joined_at')).map(m => ({ id: m.user_id, role: m.role_id, active: m.status === 'active', name: m.users?.full_name || '', at: m.joined_at })); }

  async all(t, cols, more) { const out = []; for (let i = 0; ; i += 1000) { let q = this.sb.from(t).select(cols).eq(t === 'farms' ? 'id' : 'farm_id', this.farm.id).order('id').range(i, i + 999); if (more) q = more(q); const d = need(await q); out.push(...d); if (d.length < 1000) return out; } }
  async pull() {
    const R = M.emptyRows(), from = M.since();
    await Promise.all(M.NAMES.map(async t => {
      const cols = t === 'photos' ? 'id' : ['id', ...M.COLS[t], 'created_at'].join(',');
      const more = t === 'feeding_logs' ? q => q.gte('log_date', from) : t === 'task_logs' ? q => q.or(`kind.eq.task,log_date.gte.${from}`) : null;
      for (const r of await this.all(t, cols, more)) R[t][r.id] = M.clean(t, r);
    }));
    return R;
  }
  async loadPhotos(R) {
    const want = new Set(); for (const c of Object.values(R.camels)) [c.photo_id, ...c.photo_ids].forEach(x => x && want.add(x)); for (const t of ['races', 'health_reports']) for (const r of Object.values(R[t])) if (r.photo_id) want.add(r.photo_id);
    for (const r of Object.values(R.medical_records)) r.photo_ids.forEach(x => want.add(x));
    const P = {}, miss = []; for (const id of want) if (this.photos[id]) P[id] = this.photos[id]; else if (R.photos[id]) miss.push(id);
    for (const c of chunks(miss, 5)) for (const r of need(await this.sb.from('photos').select('id,data').eq('farm_id', this.farm.id).in('id', c))) if (/^data:image\//.test(r.data)) P[r.id] = r.data;
    return P;
  }
  build(R, chat) { return M.fromRows(R, { blank: this.h.blank(), photos: this.photos, vets: this.vets, chat }); }
  local() { return M.toRows(this.h.getS(), this.farm.id); }

  /* فتح العزبة: من نسخة الجهاز أول، وبعدها مزامنة */
  async open(farm) {
    this.farm = farm; const c = await get('farm:' + farm.id);
    this.was = c?.was || M.emptyRows(); this.base = c?.base || M.emptyRows(); this.photos = c?.photos || {}; this.vets = c?.vets || []; this.rev = c?.rev || ''; this.farm.perms = farm.perms || c?.perms || [];
    if (c?.S) { this.h.setS(c.S, c.V); const l = this.local(); this.was = M.migrate(this.was, l); this.base = M.migrate(this.base, l); } return !!c?.S;
  }
  can(p) { return this.farm.perms.includes(p); }
  changed() { clearTimeout(this.t1); this.t1 = setTimeout(() => this.keep(), 300); clearTimeout(this.t2); this.t2 = setTimeout(() => this.sync(), 1200); }
  async keep() { if (!this.farm) return; try { await put('farm:' + this.farm.id, { S: this.h.getS(), V: this.h.getV(), was: this.was, base: this.base, photos: this.photos, vets: this.vets, rev: this.rev, perms: this.farm.perms, role: this.farm.role, name: this.farm.name }); } catch (e) { this.h.warn?.('keep'); } }
  set(state) { this.state = state; this.h.status?.(); }
  async sync(force) {
    if (this.busy) { this.again = true; return this.busy; }
    this.busy = this.run(force).finally(() => { this.busy = null; if (this.again) { this.again = false; this.changed(); } });
    return this.busy;
  }
  async run(force) {
    if (!this.farm || this.dead) return;
    const snap = this.local(), ch = M.diff(this.base, snap); this.pending = ch.length;
    try {
      const rev = await this.rpc('farm_revision', { p_farm: this.farm.id });
      if (!ch.length && rev === this.rev && !force) return this.set('ok');
      this.set('busy');
      const mem = (await this.farms()).find(f => f.id === this.farm.id); if (!mem) throw Object.assign(new Error('not_allowed'), { code: '42501' });
      const ps = (await this.perms()).sort(), changed = this.farm.role && (mem.role !== this.farm.role || this.farm.perms.length && this.farm.perms.join() !== ps.join()); this.farm.role = mem.role; this.farm.perms = ps; if (changed) { this.h.role?.(); }
      let now = await this.pull(), bad = [], lost = [];
      if (ch.length) { const p = M.plan(ch, this.was, now); lost = p.lost; bad = await this.push(p); if (p.ins.length + p.upd.length + p.del.length) now = await this.pull(); }
      const mems = await this.members(this.farm.id); this.vets = mems.filter(m => m.role === 'vet').map(m => ({ id: m.id, name: m.name, active: m.active }));
      Object.assign(this.photos, Object.fromEntries(Object.values(snap.photos).map(p => [p.id, p.data]))); this.photos = await this.loadPhotos(now);
      /* تعديلات صارت وقت المزامنة */
      const late = M.diff(snap, this.local()), cur = this.h.getS(), S = this.build(now, cur.chat); this.was = now; this.base = M.toRows(S, this.farm.id);
      const S2 = late.length ? this.build(M.apply(this.base, late), cur.chat) : S;
      this.rev = bad.length || lost.length ? '' : ch.length ? '' : rev; this.pending = late.length;
      if (!M.same(M.toRows(cur, this.farm.id), M.toRows(S2, this.farm.id)) || this.first !== false) this.h.setS(S2); this.first = false;
      await this.keep(); this.set('ok'); if (late.length) this.again = true;
      if (bad.length || lost.length) this.h.rejected?.(bad, lost);
    } catch (e) {
      if (e.message === 'not_allowed') { this.dead = true; await drop('farm:' + this.farm.id); this.h.removed?.(); return; }
      await this.keep(); this.set(offline(e) || !navigator.onLine ? 'offline' : 'error'); this.lastError = e; if (!offline(e)) console.error(e);
    }
  }
  async push({ ins, upd, del }) {
    const bad = [], F = this.farm.id, row = c => ({ farm_id: F, id: c.id, ...Object.fromEntries(M.COLS[c.t].map(k => [k, c.row[k]])) });
    const tryIt = async (c, f) => { const r = await f(); if (r.error) { const e = Object.assign(new Error(r.error.message), { code: r.error.code, status: r.status }); if (offline(e)) throw e; bad.push({ ...c, why: e.message }); } else if (!r.data?.length) bad.push({ ...c, why: 'not_allowed' }); };
    for (const t of M.NAMES) {
      for (const g of chunks(ins.filter(c => c.t === t), t === 'photos' ? 3 : 200)) {
        const r = await this.sb.from(t).insert(g.map(row)).select('id');
        if (r.error) { const e = Object.assign(new Error(r.error.message), { status: r.status, code: r.error.code }); if (offline(e)) throw e; if (g.length === 1) bad.push({ ...g[0], why: e.message }); else for (const c of g) await tryIt(c, () => this.sb.from(t).insert(row(c)).select('id')); }
      }
      for (const c of upd.filter(c => c.t === t)) await tryIt(c, () => { const q = this.sb.from(t).update(Object.fromEntries(c.cols.map(k => [k, c.row[k]]))).eq('id', c.id); return (t === 'farms' ? q : q.eq('farm_id', F)).select('id'); });
    }
    for (const t of [...M.NAMES].reverse()) for (const c of del.filter(c => c.t === t)) { const r = await this.sb.from(t).delete().eq('farm_id', F).eq('id', c.id).select('id'); if (r.error) { const e = Object.assign(new Error(r.error.message), { status: r.status }); if (offline(e)) throw e; bad.push({ ...c, why: e.message }); } else if (!r.data.length && ['camels', 'treatments', 'tasks', 'races', 'workers', 'medications', 'medical_records', 'expenses', 'inventory_items', 'inventory_moves', 'training_programs', 'training_sessions'].includes(t)) bad.push({ ...c, why: 'not_allowed' }); }
    return bad;
  }
  start() { const go = () => { if (!document.hidden) this.sync(); }; this.timer = setInterval(go, 15000); addEventListener('online', go); document.addEventListener('visibilitychange', () => document.hidden ? this.keep() : go()); }
  async forget() { if (this.farm) await drop('farm:' + this.farm.id); await drop('me'); }
}
root.ALM_CLOUD = { Cloud, get, put, drop, offline };
})(window);
