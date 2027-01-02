/* المضمّر: المحادثات والأوامر والملاحظات. العامل يشوف رسمة ويسمع بلغته، وما يحتاج يقرأ أو يكتب.
   الرسائل تنحفظ في الجهاز وتنرسل بالترتيب يوم يرجع الاتصال. الحماية الفعلية في قاعدة البيانات. */
(function (root) {
'use strict';
const L = root.ALM_CLOUD, LK = 'almudammer-lang', MAXS = 60;
const ls = { get: k => { try { return localStorage.getItem(k); } catch (x) { return null; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch (x) {} } };
/* [الرسمة، عربي، أوردو، هندي، بنغالي]. لازم يراجعها متكلم اللغة قبل الاعتماد */
const T = {
  m8: ['🌅', 'مسراح دورة 8 كيلو', 'صبح: 8 کلومیٹر کا چکر', 'सुबह: 8 किलोमीटर का चक्कर', 'সকালে: ৮ কিলোমিটার চক্কর'], m6: ['🌅', 'مسراح دورة 6 كيلو', 'صبح: 6 کلومیٹر کا چکر', 'सुबह: 6 किलोमीटर का चक्कर', 'সকালে: ৬ কিলোমিটার চক্কর'], mout: ['🌅', 'مسراح خاري', 'صبح: باہر لے جاؤ', 'सुबह: बाहर ले जाओ', 'সকালে: বাইরে নিয়ে যাও'],
  r8: ['🌇', 'مرواح دورة 8 كيلو', 'شام: 8 کلومیٹر کا چکر', 'शाम: 8 किलोमीटर का चक्कर', 'বিকালে: ৮ কিলোমিটার চক্কর'], r6: ['🌇', 'مرواح دورة 6 كيلو', 'شام: 6 کلومیٹر کا چکر', 'शाम: 6 किलोमीटर का चक्कर', 'বিকালে: ৬ কিলোমিটার চক্কর'], rout: ['🌇', 'مرواح خاري', 'شام: باہر لے جاؤ', 'शाम: बाहर ले जाओ', 'বিকালে: বাইরে নিয়ে যাও'],
  walk: ['🚶', 'مشي', 'پیدل چلاؤ', 'पैदल चलाओ', 'হাঁটাও'], tafheem: ['🏃', 'تفحيم', 'تفحیم', 'तफ़हीम', 'তাফহিম'],
  feed: ['🌾', 'عطها الأكل', 'کھانا دو', 'खाना दो', 'খাবার দাও'], water: ['💧', 'عطها ماي', 'پانی دو', 'पानी दो', 'পানি দাও'], wash: ['🚿', 'غسّلها', 'نہلاؤ', 'नहलाओ', 'গোসল করাও'], med: ['💊', 'عطها الدواء', 'دوا دو', 'दवा दो', 'ওষুধ দাও'],
  stop: ['⛔', 'وقّف التمرين', 'ٹریننگ بند کرو', 'ट्रेनिंग बंद करो', 'ট্রেনিং বন্ধ করো'], rest: ['😴', 'خلها ترتاح', 'آرام کرنے دو', 'आराम करने दो', 'বিশ্রাম দাও'], photo: ['📷', 'صوّرها لي', 'تصویر بھیجو', 'फ़ोटो भेजो', 'ছবি পাঠাও'], call: ['📞', 'اتصل فيني', 'مجھے فون کرو', 'मुझे फ़ोन करो', 'আমাকে ফোন করো'],
  ate: ['✅', 'كملت أكلها', 'سارا کھا لیا', 'सारा खा लिया', 'সব খেয়েছে'], weak: ['🟡', 'أكلها ضعيف', 'کم کھایا', 'कम खाया', 'কম খেয়েছে'], part: ['🔴', 'ما كملت أكلها', 'کھانا ختم نہیں کیا', 'खाना ख़त्म नहीं किया', 'খাবার শেষ করেনি'],
  limp: ['🦵', 'تعرج', 'لنگڑا رہی ہے', 'लंगड़ा रही है', 'খোঁড়াচ্ছে'], tired: ['😩', 'تعبانة', 'تھکی ہوئی ہے', 'थकी हुई है', 'ক্লান্ত'], wound: ['🩹', 'فيها جرح', 'زخم ہے', 'घाव है', 'ক্ষত আছে'],
  nofeed: ['🌾', 'العلف خلص', 'چارہ ختم', 'चारा ख़त्म', 'ঘাস-খাবার শেষ'], nowater: ['💧', 'الماي خلص', 'پانی ختم', 'पानी ख़त्म', 'পানি শেষ'],
  done: ['✅', 'تم', 'ہو گیا', 'हो गया', 'হয়ে গেছে'], unclear: ['❓', 'ما فهمت', 'سمجھ نہیں آیا', 'समझ नहीं आया', 'বুঝিনি'], problem: ['⚠️', 'مشكلة', 'مسئلہ ہے', 'समस्या है', 'সমস্যা আছে'],
  _speak: ['🎤', 'تكلم', 'بولو', 'बोलो', 'কথা বলো'], _photo: ['📷', 'صورة', 'تصویر', 'फ़ोटो', 'ছবি'], _report: ['📣', 'بلّغ', 'خبر دو', 'ख़बर दो', 'খবর দাও'], _which: ['🐪', 'أي مطية؟', 'کون سا اونٹ؟', 'कौन सा ऊँट?', 'কোন উট?'], _send: ['✅', 'أرسل', 'بھیجو', 'भेजो', 'পাঠাও'], _no: ['✖️', 'إلغاء', 'منسوخ', 'रद्द', 'বাতিল'], _listen: ['🔊', 'اسمع', 'سنو', 'सुनो', 'শোনো'], _chat: ['💬', 'المالك', 'مالک', 'मालिक', 'মালিক'], _wait: ['⏳', 'بينرسل', 'بھیج رہا ہے', 'भेज रहा है', 'পাঠানো হচ্ছে'], _all: ['🏠', 'العزبة كلها', 'سب', 'सब', 'সব']
};
const CMD = [['تدريب الصبح', ['m8', 'm6', 'mout']], ['تدريب العصر', ['r8', 'r6', 'rout']], ['تدريب', ['walk', 'tafheem', 'stop', 'rest']], ['العناية', ['feed', 'water', 'wash', 'med']], ['تواصل', ['photo', 'call']]], REP = ['ate', 'weak', 'part', 'limp', 'tired', 'wound', 'nofeed', 'nowater', 'call'], ANS = ['done', 'unclear', 'problem'], NOCAM = ['nofeed', 'nowater', 'call'], BAD = ['limp', 'tired', 'wound'];
const PHR = [...CMD.flatMap(x => x[1]), ...ANS], LN = { ar: 'عربي', ur: 'اردو', hi: 'हिन्दी', bn: 'বাংলা' }, IX = { ar: 1, ur: 2, hi: 3, bn: 4 }, VL = { ar: 'ar', ur: 'ur', hi: 'ur', bn: 'bn' }, TTS = { ar: 'ar', ur: 'ur', hi: 'hi', bn: 'bn' };
const COLS = 'id,peer,channel,sender,sender_name,kind,code,body,camel_id,file_id,med_ref,made_at,created_at,updated_at,heard_at,answer';
let A, H, MOD, cl = null, me = null, C = null, busy = null, rec = null, slow = 0, playing = '', au = null; const PIC = {};
const e = x => A.esc(x), V = () => A.V, lang = () => ls.get(LK) || '', say = t => A.say(t), role = () => cl?.farm?.role, can = p => !!cl?.farm && !cl.dead && cl.can(p), on = () => !!C;
const nid = () => H.uid() + Math.random().toString(36).slice(2, 8), lab = (k, l = lang() || 'ar') => T[k]?.[IX[l]] || k, both = k => `<span class="em" aria-hidden="true">${T[k][0]}</span><span dir="auto">${e(lab(k))}</span>`;
const isPeer = () => role() === 'worker' || role() === 'vet', peerOf = () => isPeer() ? me.id : V().th, who = id => C.mem.find(m => m.id === id)?.name || Object.values(C.msgs).find(m => m.sender === id)?.sender_name || 'عضو';
const mine = m => m.sender === me.id || (!isPeer() && m.sender !== m.peer), cam = id => A.S.camels.find(c => c.id === id);
const keep = () => C && L.put('chat:' + C.farm, C).catch(() => {});
const list = p => [...Object.values(C.msgs).filter(m => m.peer === p), ...C.out.filter(o => o.t === 'chat_messages' && o.row.peer === p && !C.msgs[o.row.id]).map(o => ({ ...o.row, sender: me.id, created_at: o.row.made_at, wait: 1 }))].sort((a, b) => a.created_at < b.created_at ? -1 : a.created_at > b.created_at ? 1 : 0);
const unread = p => Object.values(C.msgs).filter(m => (!p || m.peer === p) && !mine(m) && !m.heard_at);
const q = async x => { const r = await x; if (r.error) throw Object.assign(new Error(r.error.message), { code: r.error.code, status: r.status }); return r.data; };
const at = x => new Date(x).toLocaleString('ar-AE-u-nu-latn', { ...(x.slice(0, 10) === new Date().toISOString().slice(0, 10) ? {} : { day: 'numeric', month: 'short' }), hour: 'numeric', minute: '2-digit' });
const label = m => m.kind === 'cmd' ? T[m.code]?.[1] || m.code : m.kind === 'voice' ? 'رسالة صوتية' : m.kind === 'photo' ? 'صورة' : m.body;

/* ---------- الإرسال والمزامنة ---------- */
async function flush() {
  while (C.out.length) {
    const o = C.out[0]; let r;
    if (o.t === 'rpc') r = await cl.sb.rpc(o.fn, { p_farm: C.farm, ...o.args }); else r = await cl.sb.from(o.t).insert({ farm_id: C.farm, ...o.row });
    if (r.error && r.error.code !== '23505') {
      const x = Object.assign(new Error(r.error.message), { code: r.error.code, status: r.status }); if (L.offline(x)) throw x;
      C.out = C.out.filter(y => y !== o && !(o.t === 'chat_files' && y.row?.file_id === o.row.id));
      say(/med_needs_vet/.test(x.message) ? 'أمر الدواء ينرفض إلا من وصفة شغالة لنفس المطية' : /too_many/.test(x.message) ? 'وصلت حد الملفات لليوم' : o.t === 'rpc' ? 'ما انحفظ الجواب' : 'الرسالة ما انرسلت. يمكن تغيرت صلاحيتك.');
    } else C.out.shift();
    keep();
  }
}
async function pull() {
  const f = C.farm; let ch = 0, rows;
  const base = () => cl.sb.from('chat_messages').select(COLS).eq('farm_id', f);
  if (!C.cur) rows = await q(base().order('updated_at', { ascending: false }).limit(1000));
  else { rows = []; let from = new Date(new Date(C.cur) - 30000).toISOString(); for (;;) { const d = await q(base().gt('updated_at', from).order('updated_at').limit(1000)); rows.push(...d); if (d.length < 1000) break; from = d.at(-1).updated_at; } }
  for (const m of rows) { const o = C.msgs[m.id]; if (!o || o.updated_at !== m.updated_at) { C.msgs[m.id] = m; ch = 1; } if (!C.cur || m.updated_at > C.cur) C.cur = m.updated_at; }
  if (slow-- <= 0 || V().sec === 'notes') {
    slow = 4; const was = JSON.stringify([C.notes, C.phr, C.mem]);
    if (can('notes.read')) C.notes = await q(cl.sb.from('farm_notes').select('id,camel_id,body,file_id,author,created_by,created_at').eq('farm_id', f).order('created_at', { ascending: false }).limit(1000));
    C.phr = Object.fromEntries((await q(cl.sb.from('chat_phrases').select('id,updated_at').eq('farm_id', f))).map(x => [x.id, x.updated_at]));
    if (can('members.read')) C.mem = (await cl.members(f)).filter(m => ['worker', 'vet'].includes(m.role)).map(m => ({ id: m.id, name: m.name, role: m.role, active: m.active }));
    if (was !== JSON.stringify([C.notes, C.phr, C.mem])) ch = 1;
  }
  return ch;
}
async function sync() {
  if (!C || cl.dead) return; if (busy) return busy;
  busy = (async () => { try { const n = C.out.length; await flush(); const ch = await pull(); C.off = false; if (ch || n) { keep(); refresh(); MOD?.synced(); } warm(); } catch (x) { C.off = true; if (!L.offline(x)) console.warn(x); } })().finally(() => { busy = null; }); return busy;
}
/* الصوت اللي ما انسمع ينزل قبل، عشان يشتغل بدون إنترنت */
async function warm() { for (const m of unread().filter(m => m.file_id && m.kind === 'voice').slice(-10)) await data(m.file_id).catch(() => {}); if (role() === 'worker' && lang()) for (const k of PHR) { const id = VL[lang()] + '|' + k; if (C.phr[id]) await phrase(id).catch(() => {}); } }
const stash = (k, v) => { C.fids ??= []; if (!C.fids.includes(k)) C.fids.push(k); return L.put(k, v).catch(() => {}); };
async function data(id) { const c = await L.get('cf:' + id); if (c) return c; const d = (await q(cl.sb.from('chat_files').select('data').eq('farm_id', C.farm).eq('id', id)))[0]?.data; if (d) await stash('cf:' + id, d); return d; }
async function phrase(id) { const k = `cp:${C.farm}|${id}|${C.phr[id]}`, c = await L.get(k); if (c) return c; const d = (await q(cl.sb.from('chat_phrases').select('data').eq('farm_id', C.farm).eq('id', id)))[0]?.data; if (d) await stash(k, d); return d; }
const push = (...o) => { C.out.push(...o); keep(); refresh(); sync().then(() => C?.out.length && !C.off && sync()); };
function send(m, file) { const p = m.peer || peerOf(), id = nid(), out = []; if (file) { const f = nid(); stash('cf:' + f, file.data); out.push({ t: 'chat_files', row: { id: f, scope: 'chat', peer: p, data: file.data, seconds: file.sec || 0 } }); m.file_id = f; } out.push({ t: 'chat_messages', row: { id, peer: p, kind: m.kind, code: m.code || '', body: m.body || '', camel_id: m.camel_id || null, file_id: m.file_id || null, med_ref: m.med_ref || '', made_at: new Date().toISOString() } }); push(...out); }
function heard(ms) { const ids = ms.filter(m => !mine(m) && !m.heard_at && !m.wait).map(m => m.id); if (!ids.length) return; for (const i of ids) if (C.msgs[i]) C.msgs[i].heard_at = new Date().toISOString(); C.out.push({ t: 'rpc', fn: 'chat_heard', args: { p_ids: ids } }); keep(); setTimeout(sync, 50); }

/* ---------- الصوت ---------- */
const QUIET = 'data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA=';
async function play(key, get, done) {
  au ??= new Audio(); if (playing === key) { au.pause(); playing = ''; return refresh(); }
  au.src = QUIET; au.play().catch(() => {}); playing = key; refresh();
  try { const d = await get(); if (!d) throw new Error('none'); if (playing !== key) return; au.src = d; au.onended = () => { playing = ''; refresh(); }; await au.play(); done?.(); } catch (x) { playing = ''; refresh(); if (x.name !== 'AbortError') say(x.message === 'none' ? 'الصوت انمسح. الرسايل الصوتية تبقى 90 يوم.' : L.offline(x) ? 'ما في إنترنت. جرّب مرة ثانية.' : 'هالصوت ما ينفتح على هالتلفون'); }
}
function speak(k) { const l = TTS[lang() || 'ar'], v = root.speechSynthesis?.getVoices().find(x => x.lang.toLowerCase().startsWith(l)); if (!v) return false; const u = new SpeechSynthesisUtterance(lab(k)); u.voice = v; u.lang = v.lang; u.rate = .85; speechSynthesis.cancel(); speechSynthesis.speak(u); return true; }
function sayCmd(k, key, done) { const id = VL[lang() || 'ar'] + '|' + k; if (C.phr[id]) return play(key, () => phrase(id), done); speak(k); done?.(); }
const MIME = () => ['audio/mp4;codecs=mp4a.40.2', 'audio/mp4', 'audio/webm;codecs=opus', 'audio/webm', 'audio/ogg'].find(x => root.MediaRecorder?.isTypeSupported?.(x));
/* بعض الأجهزة ترفض خيارات تنقية الصوت، فنجرب المايك بدونها قبل ما نقول فيه مشكلة */
const mic = () => { const m = navigator.mediaDevices; return m.getUserMedia({ audio: { channelCount: 1, echoCancellation: true, noiseSuppression: true } }).catch(x => { if (x.name === 'NotAllowedError' || x.name === 'SecurityError') throw x; return m.getUserMedia({ audio: true }); }); };
async function record(to) {
  const mt = MIME(); if (!mt || !navigator.mediaDevices?.getUserMedia) return say('هالتلفون ما يدعم التسجيل'); if (rec) return;
  let st; try { st = await mic(); } catch (x) { V().micx = `${x.name}: ${x.message}`.slice(0, 160); V().micp = await navigator.permissions?.query({ name: 'microphone' }).then(p => p.state).catch(() => '') || ''; return A.open('chmicx'); }
  au?.pause(); playing = ''; const r = new MediaRecorder(st, { mimeType: mt, audioBitsPerSecond: 24000 }), parts = []; r.ondataavailable = x => x.data.size && parts.push(x.data);
  rec = { to, r, t0: Date.now(), ok: false }; const end = () => { clearInterval(rec?.iv); st.getTracks().forEach(t => t.stop()); };
  r.onstop = async () => { const x = rec; end(); rec = null; if (!x?.ok) return; const b = new Blob(parts, { type: mt.split(';')[0] }), sec = Math.min(120, Math.round((x.t1 - x.t0) / 1000)); if (sec < 1 || b.size < 200) return say('التسجيل قصير. جرّب مرة ثانية.');
    const d = await new Promise(ok => { const f = new FileReader(); f.onload = () => ok(f.result); f.readAsDataURL(b); }), dt = `data:${b.type};base64,${d.slice(d.indexOf(',') + 1)}`; if (dt.length > 1400000) return say('التسجيل طويل. قصّره شوي.'); to({ data: dt, sec }); };
  r.start(1000); A.open('chrec'); rec.iv = setInterval(() => { const el = document.getElementById('rect'); if (!el || !document.getElementById('dlg').open) { if (rec && r.state !== 'inactive' && !rec.t1) r.stop(); return; } const s = Math.floor((Date.now() - rec.t0) / 1000); el.textContent = `0:${String(Math.min(s, 59)).padStart(2, '0')}`; if (s >= MAXS && r.state === 'recording') { rec.t1 = Date.now(); r.pause(); el.textContent = '1:00'; } }, 250);
}

/* ---------- الشاشات ---------- */
const wave = (k, m, big) => `<button type="button" class="vo ${big ? 'big' : ''}" data-a="chplay:${e(m.id)}" aria-label="${playing === m.id ? 'وقّف' : 'شغّل الصوت'}"><b aria-hidden="true">${playing === m.id ? '❚❚' : '▶'}</b><i aria-hidden="true"></i></button>`;
function bubble(m) {
  const w = role() === 'worker', me1 = mine(m), c = cam(m.camel_id), f = PIC[m.file_id];
  const body = m.kind === 'cmd' ? `<div class="cm">${w ? both(m.code) : `<span class="em" aria-hidden="true">${T[m.code]?.[0] || ''}</span><span>${e(label(m))}</span>`}</div>${m.body ? `<p>${e(m.body)}</p>` : ''}` : m.kind === 'voice' ? wave('v', m) : m.kind === 'photo' ? (f ? `<img src="${e(f)}" alt="صورة من المحادثة" class="ci">` : m.file_id ? '<p class="mut">الصورة تنزل…</p>' : '<p class="mut">الصورة انمسحت</p>') : `<p style="white-space:pre-wrap" dir="auto">${e(m.body)}</p>`;
  const ans = m.sender !== m.peer && m.channel !== 'vet' ? (w ? `<div class="an">${ANS.map(k => `<button type="button" data-a="chans:${e(m.id)}:${k}" class="a-${k}" aria-pressed="${m.answer === k}">${both(k)}</button>`).join('')}</div>` : m.answer ? `<p class="tag ${m.answer === 'done' ? 'g' : m.answer === 'problem' ? 'r' : 'y'}">${T[m.answer][0]} ردّ: ${T[m.answer][1]}</p>` : '') : '';
  const tools = !isPeer() && m.sender === m.peer && !m.wait ? `<div class="row tl2">${m.channel === 'worker' ? A.btn('chfwd:' + m.id, 'أرسله للبيطري', 'q') + (can('training.write') ? A.btn('chtask:' + m.id, 'حوّله مهمة', 'q') : '') : ''}${can('notes.write') ? A.btn('chnote:' + m.id, 'احفظه ملاحظة', 'q') : ''}</div>` : '';
  return `<div class="mg ${me1 ? 'me' : ''} ${BAD.includes(m.code) ? 'bad' : ''}">${!isPeer() && me1 && m.sender !== me.id ? `<p class="mut">${e(m.sender_name)}</p>` : ''}${c ? `<div class="cc">${H.pic(c)}<b>${e(c.name)}</b></div>` : ''}${body}${w && m.kind === 'cmd' && !me1 ? `<button type="button" class="ls" data-a="chplay:${e(m.id)}">${playing === m.id ? '❚❚' : both('_listen')}</button>` : ''}${ans}<p class="mut">${at(m.made_at || m.created_at)}${me1 ? m.wait ? ` ⏳ ${e(w ? lab('_wait') : 'بينرسل')}` : m.heard_at ? ' ✓✓' + (w ? '' : ` ${m.kind === 'voice' || m.kind === 'cmd' ? 'سمعها' : 'شافها'} ${at(m.heard_at)}`) : ' ✓' : ''}</p>${tools}</div>`;
}
const feed = p => list(p).slice(-120).map(bubble).join('') || `<p class="card" style="text-align:center">${role() === 'worker' ? '💬' : 'ما في رسائل للحين.'}</p>`;
async function pics() { const need = [...new Set(list(peerOf()).slice(-120).filter(m => m.kind === 'photo' && m.file_id && !PIC[m.file_id]).map(m => m.file_id))]; for (const i of need) try { const d = await data(i); if (d) { PIC[i] = d; paint(); } } catch (x) { return; } }
function paint(end) { const b = document.getElementById('cth'); if (!b) return; const m = document.getElementById('main'), low = end || m.scrollHeight - m.scrollTop - m.clientHeight < 120, n = list(peerOf()).length; b.innerHTML = feed(peerOf()); if (low || b.dataset.n !== String(n) && mine(list(peerOf()).at(-1) || {})) m.scrollTop = m.scrollHeight; b.dataset.n = n;
  if (!document.hidden) heard(list(peerOf()).filter(x => x.kind === 'text' || x.kind === 'photo' || x.kind === 'cmd' && !isPeer())); }
function refresh() { if (!C) return; if (document.getElementById('cth')) { paint(); pics(); return; } const x = document.activeElement; if (x && /INPUT|TEXTAREA|SELECT/.test(x.tagName) || document.getElementById('dlg').open && !document.getElementById('phl')) return; if (document.getElementById('phl')) return A.open('chphr'); const t = V(); if (t.tab === 'home' || ['chat', 'notes', 'alerts'].includes(t.sec)) { const m = document.getElementById('main'), y = m.scrollTop; A.render(); m.scrollTop = y; } }
const opened = () => setTimeout(() => { paint(1); pics(); sync(); }, 0);
const LANGS = () => `<div class="lgs">${Object.entries(LN).map(([k, t]) => `<button type="button" data-a="chlang:${k}" aria-pressed="${lang() === k}" class="${lang() === k ? '' : 'q'}">${t}</button>`).join('')}</div>`;
function workerChat() {
  if (!C) return '<p class="card">يفتح المحادثة…</p>'; if (!lang()) return `<div class="card stack" style="margin-top:20px;text-align:center"><p class="em" style="font-size:56px" aria-hidden="true">🗣️</p><h1>اللغة / زبان / भाषा / ভাষা</h1>${LANGS()}</div>`;
  opened(); return `<div style="padding-top:12px">${LANGS()}</div><div id="cth" class="cth" aria-live="polite"></div><div class="cb w"><label class="rb"><span class="em" aria-hidden="true">📷</span><span dir="auto">${e(lab('_photo'))}</span><input id="chph" type="file" accept="image/*" capture="environment" hidden></label><button type="button" class="rb mic" data-a="chmic">${both('_speak')}</button><button type="button" class="rb" data-a="sheet:chwhich">${both('_report')}</button></div>`;
}
const camSel = id => `<select id="${id}" aria-label="المطية"><option value="">بدون مطية</option>${A.S.camels.map(c => `<option value="${e(c.id)}" ${V().ccam === c.id ? 'selected' : ''}>${e(c.name)}</option>`).join('')}</select>`;
function thread(p) {
  const ch = role() === 'vet' ? 'vet' : C.mem.find(m => m.id === p)?.role || list(p)[0]?.channel, act = isPeer() || C.mem.find(m => m.id === p)?.active; opened();
  return `${isPeer() ? '<h1 style="padding-top:16px">محادثة المالك</h1>' : `<div class="row sp" style="padding-top:16px"><div><h1>${e(who(p))}</h1><p class="mut">${ch === 'vet' ? 'بيطري' : 'عامل'}</p></div>${A.btn('chback', 'رجوع', 'q')}</div>`}<div id="cth" class="cth" aria-live="polite"></div>${act ? `<form class="cb" data-f="chsend"><div class="row">${camSel('ch-cam')}${ch === 'worker' ? A.btn('sheet:chcmd', 'أمر جاهز') : ''}</div><div class="row"><input id="ch-t" name="t" maxlength="2000" autocomplete="off" placeholder="اكتب رسالة" aria-label="الرسالة" style="flex:1;margin:0"><button aria-label="أرسل">➤</button></div><div class="row"><button type="button" class="q" style="flex:1" data-a="chmic">🎤 تكلم</button><label class="q bt" style="flex:1">📷 صورة<input id="chph" type="file" accept="image/*" hidden></label></div>${ch === 'vet' ? '<p class="mut">الشات للتواصل بس. العلاج يعتمده البيطري من نموذج الفحص.</p>' : ''}</form>` : '<p class="card">هالعضو ما عاد في العزبة. المحادثة للقراءة بس.</p>'}`;
}
function chats() {
  if (!C) return MOD.head('المحادثات') + '<p class="card">المحادثات تحتاج حساب وعزبة مشتركة. ادخل بحسابك من زر «حسابي».</p>'; if (isPeer()) return role() === 'worker' ? workerChat() : thread(me.id); if (V().th) return thread(V().th);
  const ids = [...new Set([...C.mem.filter(m => m.active && can(m.role === 'vet' ? 'chat.vet' : 'chat.workers')).map(m => m.id), ...Object.values(C.msgs).map(m => m.peer)])], row = p => { const l = list(p).at(-1), n = unread(p).length, r = C.mem.find(m => m.id === p)?.role; return [l?.created_at || '', `<button type="button" class="item" data-a="chopen:${e(p)}"><span class="em" aria-hidden="true">${r === 'vet' ? '🩺' : '👷'}</span><span style="flex:1"><b>${e(who(p))}</b><span class="mut">${l ? `${mine(l) ? 'إنت: ' : ''}${e(label(l)).slice(0, 60)}، ${at(l.created_at)}` : r === 'vet' ? 'بيطري' : 'عامل'}</span></span>${n ? `<span class="tag r">${n}</span>` : ''}</button>`]; };
  return MOD.head('المحادثات') + (C.off ? '<p class="warn">بدون إنترنت. اللي ترسله بيوصل يوم يرجع الاتصال.</p>' : '') + (ids.map(row).sort((a, b) => a[0] < b[0] ? 1 : -1).map(x => x[1]).join('') || `<div class="card stack"><p>ما في عامل أو بيطري عنده حساب في عزبتك. ادعهم أول، وبعدها تفتح المحادثة.</p>${can('members.manage') ? A.btn('sheet:invite', 'ادعُ عضو') : ''}</div>`) + (can('chat.workers') ? `<div class="card stack" style="margin-top:16px"><h3>أصوات الأوامر</h3><p>سجّل كل أمر مرة وحدة بصوت واحد يتكلم لغة العمال. المسجل: ${Object.keys(C.phr).length}.</p>${A.btn('sheet:chphr', 'سجّل الأصوات', 'q')}</div>` : '');
}
const nCard = n => `<section class="card stack"><div class="row sp"><div>${n.camel_id ? `<b>${e(cam(n.camel_id)?.name || '')}</b>` : '<b>العزبة</b>'}<p class="mut">${e(n.author || 'إنت')}، ${at(n.created_at)}${n.wait ? ' ⏳ بينرسل' : ''}</p></div>${!n.wait && can('notes.write') && (n.created_by === me.id || can('members.manage')) ? A.btn('sheet:chndel:' + n.id, 'احذف', 'no') : ''}</div>${n.body ? `<p style="white-space:pre-wrap" dir="auto">${e(n.body)}</p>` : ''}${n.file_id ? (PIC[n.file_id] ? `<img class="ci" src="${e(PIC[n.file_id])}" alt="صورة الملاحظة">` : `<button type="button" class="vo" data-a="chnplay:${e(n.id)}"><b aria-hidden="true">${playing === n.id ? '❚❚' : '▶'}</b><i aria-hidden="true"></i><span>${playing === n.id ? 'وقّف' : 'افتح المرفق'}</span></button>`) : ''}</section>`;
const notesOf = c => [...C.out.filter(o => o.t === 'farm_notes').map(o => ({ ...o.row, author: '', created_at: o.at, wait: 1 })).reverse(), ...C.notes].filter((n, i, a) => a.findIndex(x => x.id === n.id) === i && (!c || n.camel_id === c));
function notes() {
  if (!C) return MOD.head('الملاحظات') + '<p class="card">الملاحظات المشتركة تحتاج حساب. ادخل من زر «حسابي».</p>'; const c = V().ncam || '';
  return MOD.head('الملاحظات') + `<label style="margin-top:12px">المطية<select id="m-ncam"><option value="">الكل</option>${A.S.camels.map(x => `<option value="${e(x.id)}" ${x.id === c ? 'selected' : ''}>${e(x.name)}</option>`).join('')}</select></label>${can('notes.write') ? `<div class="row" style="margin:12px 0">${A.btn('sheet:chnadd', '✏️ اكتب ملاحظة')}${A.btn('chnmic', '🎤 ملاحظة صوتية', 'q')}</div>` : ''}${notesOf(c).slice(0, 100).map(nCard).join('') || '<p class="card">ما في ملاحظات للحين.</p>'}`;
}
const meds = c => [...Object.entries(A.S.x.medications).filter(([, m]) => m.camel_id === c && m.start_on <= H.day(0) && H.day(0) < H.addD(m.start_on, m.days)).map(([i, m]) => ['m:' + i, m.name, m.dose]), ...H.medsOn().filter(r => r.c === c).map(r => ['t:' + r.id, r.treat.name, r.treat.dose])];
const sheets = {
  chrec: () => `<div class="stack" style="text-align:center"><p class="rd" aria-hidden="true">🎤</p><p id="rect" style="font:700 32px Alexandria,sans-serif" role="timer">0:00</p><div class="row"><button type="button" class="rb ok" data-a="chrecok">${both('_send')}</button><button type="button" class="rb q" data-a="close">${both('_no')}</button></div></div>`,
  chmicx: () => { const x = V().micx || '', p = V().micp, no = /^(NotAllowed|Security)/.test(x), sys = /system/i.test(x);
    const why = no && p === 'denied' ? 'المايك محظور لهالتطبيق بالذات' : no && sys ? 'الجهاز نفسه مانع المايك عن المتصفح' : no ? 'ما انضغط على «سماح»' : /^NotFound/.test(x) ? 'الجهاز ما لقى مايك' : /^(NotReadable|Abort)/.test(x) ? 'المايك مشغول أو مقفول' : 'المايك ما اشتغل';
    const how = no && p === 'denied' ? 'افتح رابط التطبيق من المتصفح نفسه، واضغط العلامة اللي جنب العنوان فوق، بعدها الأذونات (Permissions)، وخل الميكروفون «سماح».' : no && sys ? 'إعدادات الجهاز، التطبيقات، المتصفح، الأذونات، الميكروفون: خله مسموح. وتأكد إن زر المايك العام في الخصوصية مفتوح.' : no ? 'جرّب مرة ثانية، ويوم يسألك اختر «السماح أثناء زيارة الموقع».' : /^NotFound/.test(x) ? 'لو في سماعة بلوتوث موصلة، افصلها وجرّب مرة ثانية.' : 'سكّر أي مكالمة أو تطبيق يسجل، وافصل سماعة البلوتوث، وجرّب. وتأكد إن زر المايك العام في الخصوصية مفتوح.';
    return `<div class="stack"><h2>🎤 ${why}</h2><p>${how}</p><p class="mut" dir="ltr">${e(x)}${p ? ` (${e(p)})` : ''}</p>${A.btn('close', 'تمام', 'q')}</div>`; },
  chwhich: () => `<div class="stack"><h2 style="text-align:center">${both('_which')}</h2><div class="cg">${A.S.camels.map(c => `<button type="button" class="q" data-a="sheet:chrep:${e(c.id)}">${H.pic(c)}<b>${e(c.name)}</b></button>`).join('')}<button type="button" class="q" data-a="sheet:chrep:">${both('_all')}</button></div><button type="button" class="q" data-a="close">${both('_no')}</button></div>`,
  chrep: c => { const x = cam(c); return `<div class="stack">${x ? `<div class="cc">${H.pic(x)}<h2>${e(x.name)}</h2></div>` : ''}<div class="cg">${REP.filter(k => x ? !NOCAM.includes(k) : NOCAM.includes(k)).map(k => `<button type="button" class="q" data-a="chrepsend:${k}:${e(c || '')}">${both(k)}</button>`).join('')}</div><button type="button" class="q" data-a="close">${both('_no')}</button></div>`; },
  chcmd: () => `<div class="stack"><h2>أمر لـ${e(who(V().th))}</h2><label>المطية${camSel('ch-cam2')}</label>${CMD.map(([g, l]) => `<h3>${g}</h3><div class="cg">${l.map(k => `<button type="button" class="q" data-a="chcmdsend:${k}"><span class="em" aria-hidden="true">${T[k][0]}</span><span>${T[k][1]}</span></button>`).join('')}</div>`).join('')}${A.btn('close', 'إغلاق', 'q')}</div>`,
  chmed: () => { const c = cam(V().ccam), l = c ? meds(c.id) : []; return `<div class="stack"><h2>أي دواء لـ${e(c?.name || '')}؟</h2>${l.map(([i, n, d]) => `<button type="button" class="item" data-a="chmedsend:${e(i.replace(':', '='))}"><span><b>${e(n)}</b><span class="mut">${e(d)}</span></span></button>`).join('') || '<p class="warn">ما في وصفة شغالة لهالمطية. أمر الدواء يطلع من وصفة مسجلة بس.</p>'}${A.btn('sheet:chcmd', 'رجوع', 'q')}</div>`; },
  chphr: () => { const l = V().phl || 'ur'; return `<div class="stack" id="phl"><h2>أصوات الأوامر</h2><p class="mut">الهندي والأوردو لهم تسجيل واحد. اختر اللغة، وخل متكلمها يضغط المايك ويقول الجملة.</p><div class="chips" style="margin:0">${[['ur', 'هندي وأوردو'], ['bn', 'بنغالي'], ['ar', 'عربي']].map(([k, t]) => `<button type="button" data-a="chphl:${k}" aria-pressed="${k === l}" class="${k === l ? '' : 'q'}">${t}</button>`).join('')}</div>${PHR.map(k => { const id = `${l}|${k}`; return `<div class="card row sp" style="margin:0"><div><b>${T[k][0]} ${T[k][1]}</b><p class="mut" dir="auto">${e(l === 'ur' ? `${T[k][2]} / ${T[k][3]}` : T[k][IX[l]])}</p></div><div class="row">${C.phr[id] ? `<button type="button" class="q" data-a="chphplay:${k}" aria-label="اسمع ${T[k][1]}">${playing === id ? '❚❚' : '▶'}</button>` : ''}<button type="button" class="${C.phr[id] ? 'q' : ''}" data-a="chphrec:${k}" aria-label="سجّل ${T[k][1]}">🎤</button></div></div>`; }).join('')}${A.btn('close', 'إغلاق', 'q')}</div>`; },
  chvets: id => `<div class="stack"><h2>لأي بيطري؟</h2>${C.mem.filter(m => m.role === 'vet' && m.active).map(m => A.btn(`chfwd:${id}:${m.id}`, e(m.name), 'q')).join('')}${A.btn('close', 'إلغاء', 'q')}</div>`,
  chnadd: () => A.wrap('ملاحظة يديدة', 'chnadd', `<label>المطية<select id="f-c" name="c"><option value="">العزبة كلها</option>${A.S.camels.map(c => `<option value="${e(c.id)}" ${c.id === (V().camel || V().ncam) ? 'selected' : ''}>${e(c.name)}</option>`).join('')}</select></label><label>الملاحظة<textarea id="f-b" name="b" rows="5" maxlength="4000" required></textarea></label>`),
  chndel: id => `<div class="stack"><h2>تحذف الملاحظة؟</h2><p>الحذف ما يرجع. سجل العمليات يحفظ نصها ومنو حذفها.</p><div class="row">${A.btn('chndel:' + id, 'احذف', 'no')}${A.btn('close', 'إلغاء', 'q')}</div></div>`
};
const meal = () => new Date().getHours() < 12 ? 'am' : 'pm';
const phot = async f => { const d = await H.file(f); if (!d) return; send({ kind: 'photo', camel_id: V().ccam || null }, { data: d }); };
const addNote = (row, file) => { const o = []; if (file) { const f = nid(); stash('cf:' + f, file.data); o.push({ t: 'chat_files', row: { id: f, scope: 'note', data: file.data, seconds: file.sec || 0 } }); row.file_id = f; } o.push({ t: 'farm_notes', at: new Date().toISOString(), row: { id: nid(), camel_id: row.camel_id || null, body: row.body || '', file_id: row.file_id || null } }); push(...o); slow = 0; };
const acts = {
  chopen(p) { A.close(); V().th = p; V().ccam = ''; A.acts.sec('chat'); }, chback() { V().th = ''; A.render(1); }, chlang(l) { ls.set(LK, l); tabs(); A.render(1); warm(); },
  chmic: () => record(f => send({ kind: 'voice', camel_id: V().ccam || null }, f)), chrecok() { if (!rec) return; rec.ok = true; rec.t1 ??= Date.now(); const r = rec.r; A.close(); r.stop(); },
  chplay(id) { const m = list(peerOf()).find(x => x.id === id); if (!m) return; const d = () => heard([m]); if (m.kind === 'cmd') return sayCmd(m.code, id, d); play(id, () => data(m.file_id), d); },
  chans(id, k) { const m = C.msgs[id]; if (!m) return; m.answer = k; m.heard_at ??= new Date().toISOString(); C.out.push({ t: 'rpc', fn: 'chat_answer', args: { p_id: id, p_answer: k } }); keep(); paint(); sync(); if (k === 'problem') record(f => send({ kind: 'voice', camel_id: m.camel_id }, f)); },
  chrepsend(k, c) { let body = ''; const f = { ate: 'all', weak: 'weak', part: 'part' }[k]; if (f) { const t = meal(); body = `وجبة ${t === 'am' ? 'الصبح' : 'العصر'}`; if (can('daily.log') && c) { const x = ((A.S.fl[H.day(0)] ??= {})[c] ??= {}); x[t] = f; x.by = H.curW(); } } A.close(); send({ kind: 'cmd', code: k, camel_id: c || null, body }); A.cloud?.changed(); },
  chcmdsend(k) { if (k === 'med') { if (!V().ccam) return say('اختر المطية أول'); return A.open('chmed'); } if (!V().ccam && !['call'].includes(k)) return say('اختر المطية أول'); A.close(); send({ kind: 'cmd', code: k, camel_id: V().ccam || null }); say('انرسل الأمر'); },
  chmedsend(i) { const id = i.replace('=', ':'), x = meds(V().ccam).find(y => y[0] === id); if (!x) return; A.close(); send({ kind: 'cmd', code: 'med', camel_id: V().ccam, med_ref: id, body: `${x[1]}، ${x[2]}` }); say('انرسل الأمر'); },
  chphl(l) { V().phl = l; A.open('chphr'); }, chphplay(k) { const id = `${V().phl || 'ur'}|${k}`; play(id, () => phrase(id)); },
  chphrec(k) { const id = `${V().phl || 'ur'}|${k}`; record(async f => { const r = await cl.sb.from('chat_phrases').upsert({ farm_id: C.farm, id, data: f.data }, { onConflict: 'farm_id,id' }).select('id,updated_at'); if (r.error) say('ما انحفظ. تأكد من الإنترنت وجرّب مرة ثانية.'); else { C.phr[id] = r.data[0].updated_at; keep(); } A.open('chphr'); }); },
  async chfwd(id, v) { const m = C.msgs[id], vs = C.mem.filter(x => x.role === 'vet' && x.active); if (!vs.length || !can('chat.vet')) return say('ما في بيطري عنده حساب في العزبة. ادعه أول.'); if (!v && vs.length > 1) return A.open('chvets', id); v ||= vs[0].id; let f = null; if (m.file_id) try { f = await data(m.file_id); } catch (x) { return say('ما قدرنا نفتح المرفق. جرّب مرة ثانية.'); }
    A.close(); send({ peer: v, kind: 'text', camel_id: m.camel_id, body: `من العامل ${who(m.peer)}: ${label(m)}${m.kind === 'cmd' && m.body ? `، ${m.body}` : ''}` }); if (f) send({ peer: v, kind: m.kind, camel_id: m.camel_id }, { data: f }); say('انرسل للبيطري'); },
  async chnote(id) { const m = C.msgs[id]; let f = null; if (m.file_id) try { f = await data(m.file_id); } catch (x) {} if (m.file_id && !f) return say('ما قدرنا نفتح المرفق. جرّب مرة ثانية.'); addNote({ camel_id: m.camel_id, body: `من ${who(m.peer)}: ${label(m)}` }, f && { data: f }); say('انحفظت في الملاحظات'); },
  chtask(id) { const m = C.msgs[id]; A.open('task'); const n = document.getElementById('f-note'); if (n) n.value = `من ${who(m.peer)}: ${label(m)}`.slice(0, 200); if (m.camel_id) document.querySelectorAll('#dlg [name="tc"]').forEach(x => { if (x.value === m.camel_id) x.checked = true; }); },
  chnmic: () => { const c = V().camel || V().ncam || null; record(f => addNote({ camel_id: c }, f)); },
  chnplay(id) { const n = notesOf().find(x => x.id === id); if (!n) return; data(n.file_id).then(d => { if (/^data:image/.test(d || '')) { PIC[n.file_id] = d; A.render(); } }).catch(() => {}); play(id, async () => { const d = await data(n.file_id); return /^data:image/.test(d || '') ? QUIET : d; }); },
  async chndel(id) { const r = await cl.sb.from('farm_notes').delete().eq('farm_id', C.farm).eq('id', id).select('id'); A.close(); if (r.error || !r.data.length) return say('ما انحذفت. تأكد من الإنترنت.'); C.notes = C.notes.filter(n => n.id !== id); keep(); A.render(); say('انحذفت الملاحظة'); }
};
const forms = { chsend(f) { const t = f.get('t').trim(); if (!t) return; document.getElementById('ch-t').value = ''; send({ kind: 'text', body: t, camel_id: V().ccam || null }); }, chnadd(f) { const b = f.get('b').trim(); if (!b) return say('اكتب الملاحظة'); A.close(); addNote({ camel_id: f.get('c') || null, body: b }); A.render(); say('انحفظت الملاحظة'); } };

/* ---------- التنبيهات ---------- */
function alerts() {
  if (!C) return []; const out = [], by = {}; for (const m of unread()) (by[m.peer] ??= []).push(m); const go = p => role() === 'worker' || role() === 'vet' ? 'tab:chat' : 'chopen:' + p;
  for (const [p, l] of Object.entries(by)) { for (const m of l.filter(m => BAD.includes(m.code))) out.push([`cb${m.id}`, `${cam(m.camel_id)?.name || ''}: ${T[m.code][1]}`, `بلاغ من ${who(p)}، ${at(m.made_at)}. راجع البيطري إذا يحتاج.`, go(p)]); const o = l.filter(m => !BAD.includes(m.code)).sort((a, b) => a.created_at < b.created_at ? -1 : 1), z = o.at(-1); if (z) out.push([`cm${z.id}`, role() === 'worker' ? `${T._chat[0]} ${lab('_chat')} (${o.length})` : isPeer() ? `رسالة من ${z.sender_name || 'المالك'}` : `${who(p)}: ${o.length > 1 ? `${o.length} رسائل` : 'رسالة'}`, role() === 'worker' && z.kind === 'cmd' ? lab(z.code) : label(z).slice(0, 80), go(p)]); }
  if (!isPeer()) for (const m of Object.values(C.msgs)) if ((m.answer === 'problem' || m.answer === 'unclear') && Date.now() - new Date(m.updated_at) < 864e5) out.push([`ca${m.id}-${m.answer}`, `${who(m.peer)}: ${T[m.answer][1]}`, `على: ${label(m)}${cam(m.camel_id) ? `، ${cam(m.camel_id).name}` : ''}`, go(m.peer)]);
  return out;
}

/* ---------- التشغيل ---------- */
function tabs() { const r = role(); for (const k of ['worker', 'vet']) { const t = H.TABS[k], i = t.findIndex(x => x[0] === 'chat'); if (i >= 0) t.splice(i, 1); if (r === k) t.splice(1, 0, ['chat', k === 'worker' ? lab('_chat') : 'المحادثة', 'chat']); } }
function attach(app) {
  A = app; H = A.H; MOD = root.ALM_MOD; H.IC.chat = 'M4 5h16v11H10l-5 4v-4H4zM8 9h8M8 12h5';
  Object.assign(A.sheets, sheets); Object.assign(A.acts, acts); Object.assign(A.forms, forms);
  MOD.reg(['chat', 'المحادثات', 'العمال والبيطري', H.IC.chat, () => !isPeer() && (!cl || can('chat.workers') || can('chat.vet'))], chats); MOD.reg(['notes', 'الملاحظات', 'كتابة وصوت', 'M6 3h9l4 4v14H6zM9 10h7M9 14h7M9 18h4', () => !cl || can('notes.read')], notes);
  A.views.worker.chat = workerChat; A.views.vet.chat = () => C ? thread(me.id) : chats();
  const ct = MOD.tabs; MOD.tabs = c => { const T = ct(c); if (C && can('notes.read')) T.push(['notes', 'الملاحظات', () => `${can('notes.write') ? `<div class="row" style="margin-top:12px">${A.btn('sheet:chnadd', '✏️ اكتب ملاحظة')}${A.btn('chnmic', '🎤 صوت', 'q')}</div>` : ''}${notesOf(c.id).slice(0, 50).map(nCard).join('') || '<p class="card">ما في ملاحظات لهالمطية.</p>'}`]); return T; };
  document.addEventListener('change', x => { const t = x.target; if (t.id === 'chph' && t.files[0]) { phot(t.files[0]); t.value = ''; } if (t.id === 'ch-cam' || t.id === 'ch-cam2') { V().ccam = t.value; const o = document.getElementById(t.id === 'ch-cam' ? 'ch-cam2' : 'ch-cam'); if (o) o.value = t.value; } if (t.id === 'm-ncam') { V().ncam = t.value; A.render(); } });
}
async function start(cloud, user) {
  cl = cloud; me = user; const f = cloud.farm.id, c = await L.get('chat:' + f); C = { farm: f, msgs: {}, notes: [], phr: {}, mem: [], out: [], fids: [], cur: '', ...c }; C.off = false; tabs(); A.render();
  const go = () => { if (!document.hidden) sync(); }; setInterval(go, 15000); setInterval(() => { if (document.getElementById('cth')) go(); }, 4000); addEventListener('online', go); document.addEventListener('visibilitychange', go); sync();
}
async function forget() { if (!C) return; const x = C; C = null; for (const k of x.fids || []) await L.drop(k); await L.drop('chat:' + x.farm); }
root.ALM_CHAT = { attach, start, forget, alerts, pending: () => C?.out.length || 0, test: { get C() { return C; }, sync, T, PHR } };
})(window);
