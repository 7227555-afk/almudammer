/* المضمّر: واجهات الحساب والعائلة والدعوات وسجل العمليات. تركب فوق التطبيق بدون ما تغير شاشاته. */
(function (root) {
'use strict';
const cfg = root.ALM_CONFIG || {}, L = root.ALM_CLOUD, M = root.ALM_MODEL;
const on = () => !!(cfg.url && cfg.key && root.supabase && L);
const ls = { get: k => { try { return localStorage.getItem(k); } catch (e) { return null; } }, set: (k, v) => { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch (e) {} } };
const FARM = 'almudammer-farm', JOIN = 'almudammer-join';
const ROLE = { owner: 'المالك', manager: 'العائلة', trainer: 'مضمّر', worker: 'عامل', vet: 'بيطري' }, INV = ['manager', 'trainer', 'worker', 'vet'];
const ROLE_HELP = { manager: 'يشوف ويعدل المطايا والتضمير والسباقات والأكل. ما يدعو أحد ولا يحذف مطية.', trainer: 'يدير التضمير والسباقات والأكل، ويشوف الصحة. ما يشوف الحسابات.', worker: 'يشوف المهام والمطايا ويسجل الشغل اليومي بس.', vet: 'يشوف الملفات الصحية، ويعتمد العلاج.' };
const ERR = [[/invalid_code/, 'الرمز غلط أو انتهى. اطلب رمز يديد من المالك.'], [/already_member/, 'إنت عضو في هالعزبة من قبل.'], [/not_allowed|42501|row-level/, 'ما عندك صلاحية لهالشي.'], [/Invalid login/i, 'الإيميل أو كلمة السر غلط.'], [/already registered|already exists/i, 'هالإيميل مسجل من قبل. ادخل بكلمة السر.'], [/not confirmed/i, 'أكد إيميلك أول من الرسالة اللي وصلتك.'], [/rate limit|too many requests/i, 'محاولات وايدة. انتظر شوي وجرّب.'], [/not authorized|email_address/i, 'ما نقدر نرسل إيميل لهالعنوان الحين.'], [/password/i, 'كلمة السر ضعيفة. اكتب 8 أحرف أو أكثر.'], [/must_be_family/, 'الملكية تنتقل لعضو من العائلة بس.'], [/owner_cannot_leave/, 'انقل الملكية أول، وبعدها تقدر تطلع.'], [/too_many/, 'وصلت الحد المسموح.'], [/vet_only/, 'الاعتماد للبيطري بس.']];
let A, cloud, me = null, mems = [], busy = false, dirty = false, last = null, role0;
const msg = e => L.offline(e) ? 'ما في إنترنت. جرّب مرة ثانية.' : (ERR.find(x => x[0].test(`${e.message} ${e.code}`)) || [0, 'صار خطأ. جرّب مرة ثانية.'])[1];
const run = async f => { if (busy) return; busy = true; document.querySelectorAll('#dlg button').forEach(b => b.disabled = true); try { await f(); } catch (e) { console.warn(e); const b = document.getElementById('cerr'); if (b) { b.textContent = msg(e); b.hidden = false; } else A.say(msg(e)); } finally { busy = false; document.querySelectorAll('#dlg button').forEach(b => b.disabled = false); } };
const err = '<p id="cerr" class="warn" role="alert" hidden></p>';
const can = p => cloud?.farm && !cloud.dead && cloud.can(p);
const active = () => on() && !!ls.get(FARM);
const nameOf = id => mems.find(m => m.id === id)?.name || '';

/* ---------- الحالة والشريط ---------- */
const ST = { idle: 'يفتح', busy: 'يحدّث', ok: 'متزامن', offline: 'بدون إنترنت، محفوظ في التلفون', error: 'المزامنة وقفت' };
function head() {
  const p = document.getElementById('mode'), b = document.getElementById('acc'); if (!p || !b) return; b.hidden = !on(); if (!cloud?.farm) return;
  p.textContent = `${A.S.farm.name}، ${ST[cloud.state]}${cloud.state === 'offline' && cloud.pending ? ` (${cloud.pending} تعديل بينرفع)` : ''}`;
}
/* إخفاء الأزرار للراحة بس. الحماية الفعلية في القاعدة */
function gate() {
  if (!cloud?.farm) return;
  const hide = s => document.querySelectorAll(s).forEach(x => { x.hidden = true; x.style.display = 'none'; });
  hide('[data-a="sheet:empty"],[data-a="sheet:reset"],[data-a="restore"],[data-a="sheet:reg"],[data-a^="sheet:upload"],[data-a="sheet:link"]');
  const need = { 'camels.delete': '[data-a^="sheet:del:"]', 'camels.write': '[data-a="sheet:camel"],[data-a^="sheet:camel:"],[data-a="sheet:import"],label.card:has(#addpic)', 'health.write': '[data-a="sheet:labs"],[data-a^="sheet:note:"],[data-a^="comp:"]', 'races.write': '[data-a^="sheet:race:"],[data-a^="sheet:fest"],[data-a^="sheet:entry:"]', 'training.write': '[data-a="sheet:task"],[data-a^="sheet:task:"],[data-a^="deltask:"],[data-a="sheet:workers"],[data-a="sheet:types"],[data-a="sheet:prep"],[data-a="sheet:plan"]', 'feeding.write': '[data-a="sheet:diet"]', 'daily.log': '[data-a^="ate:"],[data-a="ateall"],[data-a^="give:"],[data-a^="tick"]' };
  for (const p in need) if (!can(p)) hide(need[p]);
  if (!can('farm.update')) hide('[data-a="sheet:farm"]');
  if (!can('members.manage')) hide('[data-a="sheet:vets"],[data-a^="unlink:"]');
}
const typing = () => { const x = document.activeElement; return x && /INPUT|TEXTAREA/.test(x.tagName) && x.closest('#main') && x.value && x.type !== 'checkbox'; };
const draw = () => { if (typing()) { dirty = true; return; } dirty = false; const m = document.getElementById('main'), y = m.scrollTop; A.render(); m.scrollTop = y; };

/* ---------- النوافذ ---------- */
const pw = (n, t, x) => `<label>${t}<input id="f-${n}" name="${n}" type="password" required minlength="8" autocomplete="${x}"></label>`;
const mail = '<label>الإيميل<input id="f-email" name="email" type="email" required autocomplete="email" style="direction:ltr" autocapitalize="off"></label>';
const memCard = m => `<div class="card stack" style="margin:0"><div class="row sp"><b>${A.esc(m.name || 'بدون اسم')}${m.id === me.id ? ' (إنت)' : ''}</b><span class="tag ${m.role === 'owner' ? 'a' : ''}">${ROLE[m.role]}</span></div>${can('members.manage') && m.role !== 'owner' ? `<div class="row" style="flex-wrap:wrap">${A.btn('sheet:mrole:' + m.id, 'غيّر الدور', 'q')}${m.role === 'manager' ? A.btn('sheet:mowner:' + m.id, 'انقل له الملكية', 'q') : ''}${A.btn('sheet:mdel:' + m.id, 'ألغ العضوية', 'no')}</div>` : ''}</div>`;
const sheets = {
  account() {
    if (!me) return `<div class="stack"><h2>العزبة على أكثر من تلفون</h2><p>بحساب، إنت وعائلتك تشوفون نفس المطايا وتعدلونها، كل واحد من تلفونه.</p><div class="row">${A.btn('sheet:login', 'دخول')}${A.btn('sheet:signup', 'حساب يديد', 'q')}</div>${A.btn('close', 'بعدين', 'q')}</div>`;
    const f = cloud.farm;
    return `<div class="stack"><div><h2>${A.esc(me.name || 'حسابي')}</h2><p class="mut"><bdi>${A.esc(me.email)}</bdi></p></div>${f ? `<div class="card stack" style="margin:0"><div class="row sp"><h3>${A.esc(A.S.farm.name)}</h3><span class="tag a">${ROLE[f.role] || ''}</span></div><p>${ST[cloud.state]}${cloud.pending ? `، ${cloud.pending} تعديل ما انرفع` : ''}</p><div class="row" style="flex-wrap:wrap">${can('members.read') ? A.btn('cmembers', 'العائلة والأعضاء') : ''}${can('audit.read') ? A.btn('caudit', 'سجل العمليات', 'q') : ''}${A.btn('csync', 'حدّث الحين', 'q')}</div></div>` : ''}<div class="row" style="flex-wrap:wrap">${A.btn('cfarms', f ? 'عزبة ثانية' : 'اختر العزبة', f ? 'q' : '')}${A.btn('sheet:name', 'عدّل اسمي', 'q')}</div>${f && f.role !== 'owner' ? A.btn('sheet:leave', 'اطلع من العزبة', 'no') : ''}${A.btn('sheet:signout', 'تسجيل خروج', 'no')}${A.btn('close', 'إغلاق', 'q')}</div>`;
  },
  login: () => A.wrap('دخول', 'clogin', mail + pw('pass', 'كلمة السر', 'current-password') + err, 'ادخل') + `<div class="row" style="margin-top:12px;flex-wrap:wrap">${A.btn('sheet:signup', 'ما عندي حساب', 'q')}${A.btn('sheet:forgot', 'نسيت كلمة السر', 'q')}</div>`,
  signup: () => A.wrap('حساب يديد', 'csignup', '<label>اسمك<input id="f-name" name="name" required maxlength="80" autocomplete="name" placeholder="مثلاً: سالم"></label>' + mail + pw('pass', 'كلمة السر (8 أحرف أو أكثر)', 'new-password') + '<p class="mut">كل شخص يسوي حسابه بنفسه. اسمك يطلع لأعضاء العزبة وفي سجل العمليات.</p>' + err, 'سوّ الحساب') + `<div style="margin-top:12px">${A.btn('sheet:login', 'عندي حساب', 'q')}</div>`,
  forgot: () => A.wrap('نسيت كلمة السر', 'cforgot', '<p>بنرسل لك رابط تغير منه كلمة السر.</p>' + mail + err, 'أرسل'),
  newpass: () => A.wrap('كلمة سر يديدة', 'cnewpass', pw('pass', 'كلمة السر اليديدة', 'new-password') + err),
  name: () => A.wrap('اسمي', 'cname', A.inp('name', 'الاسم', me.name, 'required maxlength="80"') + err),
  farms: () => `<div class="stack"><h2>عزبك</h2>${(last || []).map(f => `<button type="button" class="item" data-a="copen:${A.esc(f.id)}"><span style="flex:1"><b>${A.esc(f.name)}</b><span class="mut">${ROLE[f.role]}</span></span>${cloud.farm?.id === f.id ? '<span class="tag a">مفتوحة</span>' : ''}</button>`).join('') || '<p class="card">ما عندك عزبة للحين. سوّ وحدة، أو اكتب الرمز اللي وصلك.</p>'}<form data-f="cjoin" class="card stack" style="margin:0"><h3>عندي رمز دعوة</h3><label>الرمز<input id="f-code" name="code" required value="${A.esc(ls.get(JOIN) || '')}" autocomplete="off" autocapitalize="characters" placeholder="XXXX-XXXX-XXXX" style="direction:ltr;text-align:center"></label>${err}<button>انضم</button></form>${A.btn('sheet:newfarm', 'سوّ عزبة يديدة', (last || []).length ? 'q' : '')}${A.btn('close', 'إغلاق', 'q')}</div>`,
  joinok: () => `<div class="stack"><h2>${A.esc(last.farm_name)}</h2><p>${A.esc(last.invited_by || 'المالك')} يدعوك تنضم بصفة <b>${A.esc(last.role_name)}</b>.</p><p class="mut">${ROLE_HELP[last.role_id] || ''}</p>${err}<div class="row">${A.btn('cjoinok', 'انضم')}${A.btn('cjoinno', 'لا', 'q')}</div></div>`,
  newfarm() {
    const S = root.ALM_LOCAL || A.S, n = S.camels.length, demo = S.camels.some(c => /^78400000000000\d$/.test(c.chip));
    return A.wrap('عزبة يديدة', 'cnewfarm', A.inp('name', 'اسم العزبة', demo ? '' : S.farm.name, 'required maxlength="80"') + A.inp('place', 'المنطقة', demo ? '' : S.farm.place, 'maxlength="80"') + `<label>الإمارة<select id="f-em" name="em">${A.opt(A.EM, S.farm.em)}</select></label>` + (n ? `<label class="row" style="font-size:16px"><input type="checkbox" id="f-up" name="up" ${demo ? '' : 'checked'} style="width:24px;min-height:24px;margin:0;flex:none"><span>ارفع بيانات هالتلفون (${n} مطايا)</span></label>${demo ? '<p class="mut">فيها مطايا تجريبية من النموذج، عشان جذي خليناها بدون اختيار.</p>' : ''}<p class="mut">العلاجات المعتمدة في التجربة ترجع "بانتظار البيطري"، لأن الاعتماد للبيطري بحسابه. بيانات التلفون الأصلية تتم مكانها.</p>` : '') + err, 'سوّ العزبة');
  },
  members() {
    const act = mems.filter(m => m.active), tr = last?.transfer;
    return `<div class="stack"><h2>العائلة والأعضاء (${act.length})</h2>${tr ? `<div class="warn stack"><p>طلب نقل الملكية لـ${A.esc(nameOf(tr.to_user))} ينتظر موافقته.</p>${A.btn('ctcancel', 'ألغ الطلب', 'q')}</div>` : ''}${act.map(memCard).join('')}${can('members.manage') ? `${A.btn('sheet:invite', 'ادعُ عضو')}${A.btn('cperms', 'صلاحيات الأدوار', 'q')}${last?.inv?.length ? `<h3>دعوات تنتظر</h3>${last.inv.map(i => `<div class="card row sp" style="margin:0"><div><b>${A.esc(i.label || ROLE[i.role_id])}</b><p class="mut">${ROLE[i.role_id]}، لين ${A.fmt(i.expires_at.slice(0, 10))}</p></div>${A.btn('crevoke:' + i.id, 'ألغ', 'no')}</div>`).join('')}` : ''}` : '<p class="mut">الدعوات عند مالك العزبة بس.</p>'}${last?.sub ? `<h3>الاشتراك</h3><p>${last.sub.plan === 'free' ? 'مجاني' : A.esc(last.sub.plan)}. واحد للعزبة كلها، مهما زاد الأعضاء.</p>` : ''}${A.btn('close', 'إغلاق', 'q')}</div>`;
  },
  perms() { const r = last.role, cur = id => { const o = last.over.find(x => x.role_id === r && x.permission_id === id); return o ? o.allowed : last.base.some(x => x.role_id === r && x.permission_id === id); };
    return `<div class="stack"><h2>صلاحيات الأدوار</h2><p class="mut">التغيير يمشي على كل اللي عندهم هالدور في هالعزبة، والقاعدة نفسها تطبقه.</p><div class="chips" style="margin:0">${INV.map(x => `<button type="button" data-a="cprole:${x}" aria-pressed="${x === r}" class="${x === r ? '' : 'q'}">${ROLE[x]}</button>`).join('')}</div>${last.perms.filter(p => p.customizable).sort((a, b) => a.id.localeCompare(b.id)).map(p => `<label class="card row" style="margin:0;font-size:16px"><input type="checkbox" data-perm="${A.esc(p.id)}" ${cur(p.id) ? 'checked' : ''} style="width:24px;min-height:24px;margin:0;flex:none"><span>${A.esc(p.name_ar)}</span></label>`).join('')}${err}<p class="mut">ما تتغير: الدعوات والأعضاء والاشتراك والملكية للمالك بس، واعتماد العلاج للبيطري بس.</p>${A.btn('cmembers', 'رجوع', 'q')}</div>`; },
  invite: r => A.wrap('دعوة عضو', 'cinvite', `<label>الدور<select id="f-role" name="role">${INV.map(x => `<option value="${x}" ${x === r ? 'selected' : ''}>${ROLE[x]}</option>`).join('')}</select></label>${Object.entries(ROLE_HELP).map(([k, t]) => `<p class="mut"><b>${ROLE[k]}:</b> ${t}</p>`).join('')}` + A.inp('label', 'لمنو؟ (عشان تعرفها)', '', 'maxlength="80" placeholder="مثلاً: الوالد"') + err, 'سوّ الرمز'),
  code: () => `<div class="stack"><h2>رمز الدعوة جاهز</h2><div class="code">${A.esc(last.code)}</div><p>أرسله لـ${A.esc(last.label || 'العضو')} بروحه. يشتغل مرة وحدة، لين ${A.fmt(last.expires_at.slice(0, 10))}.</p><p class="warn">اللي عنده الرمز يقدر ينضم، فلا تحطه في مجموعة.</p>${A.btn('cshare', 'أرسله')}${A.btn('cmembers', 'تم', 'q')}</div>`,
  mrole: id => A.wrap(`دور ${A.esc(nameOf(id))}`, 'cmrole', `<label>الدور<select id="f-role" name="role">${INV.map(x => `<option value="${x}" ${mems.find(m => m.id === id)?.role === x ? 'selected' : ''}>${ROLE[x]}</option>`).join('')}</select></label>` + err),
  mdel: id => `<div class="stack"><h2>تلغي عضوية ${A.esc(nameOf(id))}؟</h2><p>ما بيقدر يشوف العزبة من هاللحظة. اللي سجله قبل يتم محفوظ باسمه.</p>${err}<div class="row">${A.btn('cremove:' + id, 'ألغ العضوية', 'no')}${A.btn('cmembers', 'رجوع', 'q')}</div></div>`,
  mowner: id => `<div class="stack"><h2>تنقل الملكية لـ${A.esc(nameOf(id))}؟</h2><p>بعد ما يوافق من حسابه، يصير هو المالك ويدير الأعضاء والاشتراك. إنت بتصير من العائلة، وما تقدر ترجعها إلا بموافقته.</p>${err}<div class="row">${A.btn('ctransfer:' + id, 'أرسل الطلب')}${A.btn('cmembers', 'رجوع', 'q')}</div></div>`,
  tin: () => `<div class="stack"><h2>طلب نقل ملكية</h2><p>المالك يبا ينقل ملكية ${A.esc(A.S.farm.name)} لك. بتصير مسؤول عن الأعضاء والاشتراك.</p>${err}<div class="row">${A.btn('ctyes', 'موافق')}${A.btn('ctno', 'أرفض', 'no')}</div></div>`,
  leave: () => `<div class="stack"><h2>تطلع من ${A.esc(A.S.farm.name)}؟</h2><p>ما بتقدر تشوفها إلا بدعوة يديدة.</p>${err}<div class="row">${A.btn('cleave', 'اطلع', 'no')}${A.btn('close', 'إلغاء', 'q')}</div></div>`,
  signout: () => `<div class="stack"><h2>تسجيل خروج؟</h2>${cloud.pending ? `<p class="warn">في ${cloud.pending} تعديل ما انرفع للحين. إذا طلعت الحين بيضيع.</p>` : '<p>بيانات العزبة بتنمسح من هالتلفون، وتتم محفوظة في حسابك.</p>'}<div class="row">${A.btn('csignout', 'خروج', 'no')}${A.btn('close', 'إلغاء', 'q')}</div></div>`,
  audit() {
    const T = { camels: 'مطية', races: 'سباق', health_reports: 'فحص', treatments: 'علاج', treatment_logs: 'إعطاء دواء', camel_weights: 'وزن', camel_notes: 'ملاحظة', tasks: 'مهمة', task_logs: 'إنجاز مهمة', workers: 'عامل', feeding_plans: 'مقادير الأكل', feeding_logs: 'الأكل والماء', week_schedules: 'الجدول الأسبوعي', farm_settings: 'الإعدادات', farms: 'بيانات العزبة', farm_members: 'عضوية', farm_invitations: 'دعوة', ownership_transfers: 'نقل الملكية', photos: 'صورة', treatment_assignments: 'مسؤول الدواء', expenses: 'حركة مالية', inventory_items: 'صنف مخزون', inventory_moves: 'حركة مخزون', training_programs: 'برنامج تدريب', training_sessions: 'تمرين', camel_measures: 'قياسات', medical_records: 'سجل طبي', medications: 'دواء', medication_logs: 'إعطاء دواء', worker_files: 'ملف عامل', worker_pay: 'راتب', chat_phrases: 'صوت أمر', farm_notes: 'ملاحظة', attendance: 'حضور', farm_role_overrides: 'صلاحية دور', subscriptions: 'الاشتراك' };
    const F = { name: 'الاسم', sex: 'الجنس', age_class: 'السن', coat: 'اللون', chip: 'الشريحة', born: 'الميلاد', breed: 'السلالة', father: 'الأب', mother: 'الأم', trainer: 'المضمّر', next_vaccine: 'التطعيم', photo_id: 'الصورة', photo_ids: 'الصور', race_date: 'التاريخ', track: 'الميدان', event: 'السباق', heat: 'الشوط', km: 'المسافة', result_time: 'التوقيت', position: 'المركز', prep_start: 'بداية المفحام', status: 'الحالة', dose: 'الجرعة', role_id: 'الدور', meals: 'المقادير', water: 'الماء', am: 'الصبح', noon: 'الظهر', pm: 'العصر', vals: 'القيم', value: 'القيمة', place: 'المنطقة', emirate: 'الإمارة', title: 'العنوان', amount: 'المبلغ', category: 'التصنيف', quantity: 'الرصيد الافتتاحي', qty: 'الكمية', withdraw_until: 'فترة السحب', follow_on: 'المراجعة', salary: 'الراتب', performance: 'الأداء', effort: 'الجهد', tag: 'الرقم التعريفي', owner_name: 'المالك', season: 'الموسم', prize: 'الجائزة', allowed: 'مسموح', active: 'على راس عمله', archived: 'مؤرشف', low_at: 'حد الطلب', expires_on: 'الانتهاء' };
    const V = { insert: 'أضاف', update: 'عدّل', delete: 'حذف' }, S = { types: 'قائمة المهام', prep: 'خطوات التجهيز', prepDays: 'أيام التجهيز', plan: 'خطة المفحام', foods: 'قائمة الأكل' };
    const W = { all: 'كملت أكلها', weak: 'أكلها ضعيف', part: 'ما كملت', pending: 'بانتظار', approved: 'معتمد', clear: 'سليم', old: 'قديم', accepted: 'انقبلت', revoked: 'ملغية', removed: 'ملغي', active: 'فعّال', expired: 'منتهية', left: 'طلع', declined: 'مرفوض', cancelled: 'ملغي', true: 'نعم', false: 'لا' };
    const cam = id => A.S.camels.find(c => c.id === id)?.name || '', val = v => { const t = v == null || v === '' ? 'فاضي' : typeof v === 'object' ? '…' : String(ROLE[v] || W[v] || (/^\d{4}-\d\d-\d\d$/.test(v) ? A.fmt ? A.fmt(v) : v : v)); return A.esc(t.length > 40 ? t.slice(0, 40) + '…' : t); };
    return `<div class="stack"><h2>سجل العمليات</h2>${(last || []).map(r => { const d = r.new_data || r.old_data || {}, who = r.table_name === 'farm_members' ? nameOf(d.user_id) : '', w = r.table_name === 'farm_settings' ? S[d.id] : who || d.name || cam(d.camel_id) || d.label || '', at = new Date(r.at);
      return `<div class="card" style="margin:0"><p><b>${A.esc(r.actor_name || nameOf(r.actor_id) || 'النظام')}</b> ${V[r.action]} ${T[r.table_name] || A.esc(r.table_name)}${w ? `: <b>${A.esc(w)}</b>` : ''}</p>${r.changed.some(k => F[k]) ? `<p class="mut">${r.changed.filter(k => F[k]).slice(0, 4).map(k => `${F[k]}: ${val(r.old_data?.[k])} ← ${val(r.new_data?.[k])}`).join('، ')}</p>` : ''}<p class="mut">${at.toLocaleString('ar-AE-u-nu-latn', { day: 'numeric', month: 'long', hour: 'numeric', minute: '2-digit' })}</p></div>`; }).join('') || '<p class="card">ما في عمليات للحين.</p>'}${last?.length >= 50 && last.length % 50 === 0 ? A.btn('cmore', 'حمّل أكثر', 'q') : ''}${A.btn('close', 'إغلاق', 'q')}</div>`;
  }
};

/* ---------- العمليات ---------- */
const link = c => location.origin + location.pathname + '#join=' + c;
async function members() { mems = await cloud.members(cloud.farm.id); const o = { transfer: null }; if (can('members.manage')) { const now = new Date().toISOString(); const q = async x => { const r = await x; if (r.error) throw r.error; return r.data; }; [o.inv, [o.transfer], [o.sub]] = await Promise.all([q(cloud.sb.from('farm_invitations').select('id,role_id,label,expires_at').eq('farm_id', cloud.farm.id).eq('status', 'pending').gt('expires_at', now).order('created_at')), q(cloud.sb.from('ownership_transfers').select('id,to_user').eq('farm_id', cloud.farm.id).eq('status', 'pending')), q(cloud.sb.from('subscriptions').select('plan,status').eq('farm_id', cloud.farm.id))]); } last = o; A.open('members'); }
async function perms(role) { const q = async x => { const r = await x; if (r.error) throw r.error; return r.data; }; const [p, base, over] = await Promise.all([q(cloud.sb.from('permissions').select('id,name_ar,customizable')), q(cloud.sb.from('role_permissions').select('role_id,permission_id')), q(cloud.sb.from('farm_role_overrides').select('role_id,permission_id,allowed').eq('farm_id', cloud.farm.id))]); last = { role, perms: p, base, over }; A.open('perms'); }
async function farms() { last = await cloud.farms(); A.open('farms'); }
async function audit(more) { const r = await cloud.sb.from('audit_logs').select('id,actor_id,actor_name,action,table_name,changed,old_data,new_data,at').eq('farm_id', cloud.farm.id).order('id', { ascending: false }).limit(50).lt('id', more ? last.at(-1).id : Number.MAX_SAFE_INTEGER); if (r.error) throw r.error; if (!mems.length) mems = await cloud.members(cloud.farm.id); last = more ? [...last, ...r.data] : r.data; A.open('audit'); }
async function enter(id) { if (cloud.farm && cloud.farm.id !== id) { await cloud.sync(); await cloud.keep(); } ls.set(FARM, id); location.reload(); }
const acts = {
  cmembers: () => run(members), cfarms: () => run(farms), caudit: () => run(() => audit()), cmore: () => run(() => audit(true)),
  cperms: () => run(() => perms('manager')), cprole: r => { last.role = r; A.open('perms'); },
  csync: () => run(async () => { await cloud.sync(true); A.open('account'); }),
  copen: id => run(() => enter(id)),
  cjoinok: () => run(async () => { const f = await cloud.rpc('accept_invitation', { p_code: ls.get(JOIN) }); ls.set(JOIN, null); await enter(f); }),
  cjoinno() { ls.set(JOIN, null); A.close(); },
  cshare: () => run(async () => { const t = `انضم لـ${A.S.farm.name} في تطبيق المضمّر.\nالرمز: ${last.code}\n${link(last.code)}`; if (navigator.share) try { await navigator.share({ text: t }); return; } catch (e) { if (e.name === 'AbortError') return; } try { await navigator.clipboard.writeText(t); A.say('انتسخت الدعوة. الصقها في الواتساب.'); } catch (e) { A.say('انسخ الرمز من الشاشة'); } }),
  crevoke: id => run(async () => { await cloud.rpc('revoke_invitation', { p_id: id }); await members(); }),
  cremove: id => run(async () => { await cloud.rpc('remove_member', { p_farm: cloud.farm.id, p_user: id }); await members(); A.say('التغت العضوية'); cloud.sync(true); }),
  ctransfer: id => run(async () => { await cloud.rpc('request_ownership_transfer', { p_farm: cloud.farm.id, p_to: id }); await members(); A.say('انرسل الطلب. يوافق عليه من حسابه.'); }),
  ctcancel: () => run(async () => { await cloud.rpc('cancel_ownership_transfer', { p_farm: cloud.farm.id }); await members(); }),
  ctyes: () => run(async () => { await cloud.rpc('respond_ownership_transfer', { p_id: last.tin, p_accept: true }); location.reload(); }),
  ctno: () => run(async () => { await cloud.rpc('respond_ownership_transfer', { p_id: last.tin, p_accept: false }); A.close(); A.say('انرفض الطلب'); }),
  cleave: () => run(async () => { await cloud.sync(); await cloud.rpc('remove_member', { p_farm: cloud.farm.id, p_user: me.id }); await root.ALM_CHAT?.forget(); await cloud.forget(); ls.set(FARM, null); location.reload(); }),
  csignout: () => run(async () => { const f = cloud.farm; await root.ALM_CHAT?.forget(); cloud.farm = null; if (f) await L.drop('farm:' + f.id); await L.drop('me'); await cloud.sb.auth.signOut({ scope: 'local' }); ls.set(FARM, null); location.reload(); })
};
const after = async () => { const u = await cloud.user(); me = { id: u.id, email: u.email, name: u.user_metadata?.full_name || '' }; if (ls.get(JOIN)) { const c = ls.get(JOIN); try { return await peek(c); } catch (e) { ls.set(JOIN, null); } } const f = await cloud.farms(); if (f.length === 1) return enter(f[0].id); last = f; A.open('farms'); };
async function peek(c) { const r = (await cloud.rpc('peek_invitation', { p_code: c }))[0]; ls.set(JOIN, c); last = r; A.open('joinok'); }
const home = () => location.origin + location.pathname;
const forms = {
  clogin: f => run(async () => { const r = await cloud.sb.auth.signInWithPassword({ email: f.get('email').trim(), password: f.get('pass') }); if (r.error) throw r.error; await after(); }),
  csignup: f => run(async () => { const r = await cloud.sb.auth.signUp({ email: f.get('email').trim(), password: f.get('pass'), options: { data: { full_name: f.get('name').trim() }, emailRedirectTo: home() } }); if (r.error) throw r.error; if (!r.data.session) { A.close(); return A.say('افتح إيميلك وأكد الحساب، وبعدها ادخل.'); } await after(); }),
  cforgot: f => run(async () => { const r = await cloud.sb.auth.resetPasswordForEmail(f.get('email').trim(), { redirectTo: home() }); if (r.error) throw r.error; A.close(); A.say('إذا الإيميل مسجل، بيوصلك الرابط.'); }),
  cnewpass: f => run(async () => { const r = await cloud.sb.auth.updateUser({ password: f.get('pass') }); if (r.error) throw r.error; A.close(); A.say('تغيرت كلمة السر'); }),
  cname: f => run(async () => { const n = f.get('name').trim(), r = await cloud.sb.from('users').update({ full_name: n }).eq('id', me.id).select('id'); if (r.error) throw r.error; me.name = n; await cloud.sb.auth.updateUser({ data: { full_name: n } }); await L.put('me', me).catch(() => {}); A.close(); A.say('انحفظ الاسم'); }),
  cjoin: f => run(() => peek(f.get('code').trim())),
  cnewfarm: f => run(async () => {
    const src = f.get('up') ? M.forUpload(root.ALM_LOCAL || A.S) : A.blank(); src.farm = { name: f.get('name').trim(), place: f.get('place').trim(), em: f.get('em') };
    const id = await cloud.rpc('create_farm', { p_name: src.farm.name, p_place: src.farm.place, p_emirate: src.farm.em });
    /* تنحفظ كتعديلات تنتظر الرفع، فلو انقطع النت تكمل بروحها */
    await L.put('farm:' + id, { S: src, V: null, was: M.emptyRows(), base: M.emptyRows(), photos: {}, vets: [], rev: '', perms: [], role: 'owner', name: src.farm.name }); ls.set(FARM, id); location.reload();
  }),
  cinvite: f => run(async () => { const r = (await cloud.rpc('create_invitation', { p_farm: cloud.farm.id, p_role: f.get('role'), p_label: f.get('label').trim() }))[0]; last = { ...r, label: f.get('label').trim() }; A.open('code'); }),
  cmrole: f => run(async () => { await cloud.rpc('set_member_role', { p_farm: cloud.farm.id, p_user: A.arg(), p_role: f.get('role') }); await members(); A.say('تغير الدور'); cloud.sync(true); })
};

/* ---------- التشغيل ---------- */
function setRole() {
  const r = cloud.farm.role, R = A.ROLES; for (const k in R) delete R[k];
  if (r === 'vet') R.vet = 'البيطري'; else if (r === 'worker') R.worker = 'العامل'; else { R.owner = 'العزبة'; if (can('daily.log')) R.worker = 'شاشة العامل'; }
  if (!R[A.V.role]) { A.V.role = Object.keys(R)[0]; A.V.tab = 'home'; A.V.camel = null; }
  if (r === 'vet') A.V.vet = me.id;
  const w = 'm' + me.id.replace(/-/g, ''); if (r === 'worker' && A.S.workers.some(x => x.id === w) && !A.S.workers.some(x => x.id === A.V.wk)) A.V.wk = w;
}
function overrides() {
  const no = () => A.say('هالخيار للتجربة بدون حساب بس');
  Object.assign(A.acts, { empty: no, reset: no, restore: no, dorestore: no, addvet: no, accept: no, unlink: id => mems.length ? A.open('mdel', id) : run(async () => { mems = await cloud.members(cloud.farm.id); A.open('mdel', id); }) });
  A.sheets.vets = () => sheets.invite('vet'); A.sheets.upload = A.sheets.labs;
  A.views.vet.me = () => `<h1 style="padding-top:16px">حسابي</h1><div class="card stack"><dl><dt>الاسم</dt><dd>${A.esc(me.name)}</dd><dt>العزبة</dt><dd>${A.esc(A.S.farm.name)}</dd></dl>${A.btn('sheet:account', 'إعدادات الحساب', 'q')}</div>`;
}
async function transferCheck() { const r = await cloud.sb.from('ownership_transfers').select('id').eq('farm_id', cloud.farm.id).eq('to_user', me.id).eq('status', 'pending'); if (r.data?.[0] && !document.getElementById('dlg').open) { last = { tin: r.data[0].id }; A.open('tin'); } }
const hooks = {
  blank: () => A.blank(), getS: () => A.S, getV: () => A.V,
  setS(S, V) { A.S = A.up(S); if (V) A.V = V; if (cloud.ready) { setRole(); draw(); } },
  status: () => { head(); if (cloud.state === 'ok') root.ALM_MOD?.synced(); }, role() { A.say('تغيرت صلاحياتك في العزبة'); setTimeout(() => location.reload(), 1200); },
  warn: () => A.say('ذاكرة التلفون ممتلئة، فالحفظ بدون إنترنت ما يشتغل'),
  removed() { root.ALM_CHAT?.forget(); ls.set(FARM, null); A.say('ما عاد عندك وصول لهالعزبة'); setTimeout(() => location.reload(), 1800); },
  rejected(bad, lost) { const has = x => bad.some(b => b.why.includes(x)); A.say(has('insufficient_stock') ? 'المخزون ما يكفي. يمكن جهاز ثاني صرف قبلك. الرصيد تحدث الحين.' : has('worker_has_records') || has('archive_needs_staff_manage') ? 'العامل عليه سجل (ملف أو حضور أو راتب)، فما ينحذف. اللي يدير العمال يأرشفه.' : has('item_has_moves') ? 'هالصنف عليه حركات، فما ينحذف. أرشفه.' : bad.some(b => b.t === 'inventory_moves' && b.op === 'del') ? 'حركة أقدم من يوم ما تنحذف. سجّل حركة عكسية.' : bad.length ? (bad.some(b => /not_allowed|row-level|vet_only|permission/.test(b.why)) ? 'تعديل ما انحفظ، لأن دورك ما يسمح فيه' : 'في تعديل ما انحفظ. راجع البيانات وجرّب مرة ثانية.') : 'عضو ثاني عدّل أو حذف نفس السجل، فخلينا نسخته'); }
};
function attach(app) {
  A = app; const h = /^#join=([A-Za-z0-9-]{8,20})$/.exec(location.hash); if (h) { ls.set(JOIN, h[1]); history.replaceState(null, '', location.pathname); }
  document.addEventListener('change', e => { const t = e.target; if (!t.dataset.perm) return; const on = t.checked, role = last.role; run(async () => { try { await cloud.rpc('set_role_permission', { p_farm: cloud.farm.id, p_role: role, p_permission: t.dataset.perm, p_allowed: on }); await perms(role); A.say('انحفظت الصلاحية'); } catch (x) { t.checked = !on; throw x; } }); });
  Object.assign(A.sheets, sheets); Object.assign(A.acts, acts); Object.assign(A.forms, forms);
  if (!on()) return; cloud = new L.Cloud(cfg, hooks); root.ALM = cloud;
  cloud.sb.auth.onAuthStateChange(e => { if (e === 'PASSWORD_RECOVERY') setTimeout(() => A.open('newpass'), 300); });
  new MutationObserver(gate).observe(document.getElementById('main'), { childList: true }); new MutationObserver(gate).observe(document.getElementById('dlg'), { childList: true });
}
/* بدون عزبة مفتوحة: التطبيق يشتغل مثل قبل بالضبط */
async function idle() {
  if (!on()) return; head(); const u = await cloud.user().catch(() => null); if (u) me = { id: u.id, email: u.email, name: u.user_metadata?.full_name || '' };
  if (ls.get(JOIN)) { if (me) run(() => peek(ls.get(JOIN))); else A.open('account'); }
}
async function boot(local) {
  root.ALM_LOCAL = local; const id = ls.get(FARM), u = await cloud.user().catch(() => null), c = await L.get('farm:' + id);
  me = u ? { id: u.id, email: u.email, name: u.user_metadata?.full_name || '' } : await L.get('me');
  if (!me) { ls.set(FARM, null); return false; }
  L.put('me', me).catch(() => {});
  A.S = A.blank(); A.V = A.V0(); overrides();
  const has = await cloud.open({ id, role: c?.role || '', perms: c?.perms || [] });
  if (!A.V) A.V = A.V0();
  A.cloud = cloud; if (!has) { await cloud.sync(true); if (!cloud.farm || cloud.dead) return true; if (!cloud.farm.role) { A.render(); head(); A.say('ما قدرنا نفتح العزبة. تأكد من الإنترنت.'); cloud.ready = true; cloud.start(); return true; } }
  cloud.ready = true; setRole(); A.render(); head(); root.ALM_CHAT?.start(cloud, me); if (has) cloud.sync(true).then(() => { if (cloud.farm?.role) { setRole(); draw(); } });
  cloud.start(); setInterval(() => { if (dirty) draw(); }, 1000); transferCheck().catch(() => {}); if (ls.get(JOIN)) run(() => peek(ls.get(JOIN)));
  return true;
}
root.ALM_UI = { who: () => me?.name || '', active, attach, boot, idle, head };
})(window);
