"""اختبار كامل بمتصفحات مستقلة: المالك والوالد والعامل والبيطري والغريب. التشغيل: tests/stack.sh ثم python3 tests/family.py"""
import re, sys, time
from playwright.sync_api import sync_playwright
U='http://localhost:8130/almudammer/'; ok=[0,0]; SH=sys.argv[1] if len(sys.argv)>1 else None
def t(n,c,got=''):
    ok[0 if c else 1]+=1; print(('نجح  ' if c else 'فشل  ')+n+('' if c else f'   <-- {got}'))
with sync_playwright() as p:
    b=p.chromium.launch(); errs=[]
    class P:
        def __init__(s,name,w=390,h=844):
            s.n=name; s.c=b.new_context(viewport={'width':w,'height':h},bypass_csp=True); s.p=s.c.new_page(); s.p.on('pageerror',lambda e:errs.append(name+': '+str(e))); s.p.on('console',lambda m:errs.append(name+' console: '+m.text) if m.type=='error' and 'Failed to load' not in m.text and 'ERR_INTERNET' not in m.text else None); s.p.goto(U)
        def a(s,x): s.p.locator(f'[data-a="{x}"]:visible').last.click()
        def ok(s): s.p.click('#dlg form button:not([type=button])')
        def signup(s):
            s.a('sheet:account'); s.a('sheet:signup'); s.p.fill('#f-name',s.n); s.p.fill('#f-email',f'u{abs(hash(s.n))}@test.invalid'); s.p.fill('#f-pass','pass-word-1'); s.ok()
        def has(s,x,ms=6000):
            try: s.p.locator('#main',has_text=x).wait_for(timeout=ms); return True
            except Exception: return False
        def sync(s): s.p.evaluate('ALM.sync(true).then(()=>1)'); s.p.wait_for_function("!ALM.busy")
        def shot(s,n): SH and s.p.screenshot(path=f'{SH}/{n}.png')
        def api(s,js): return s.p.evaluate(js)
        def done(s): s.p.wait_for_function("!ALM.busy&&ALM.state=='ok'&&!ALM_MODEL.diff(ALM.base,ALM.local()).length",timeout=9000)
    son=P('حمد'); t('بدون حساب: التطبيق يشتغل مثل قبل', son.has('عزبة الوادي'))
    # بيانات المالك المحلية قبل الحساب
    son.a('tab:more'); son.a('sec:farm'); son.a('sheet:empty'); son.a('empty'); son.a('sheet:camel'); son.p.fill('#f-name','ريمان'); son.p.select_option('#f-age','لقايا'); son.p.fill('#f-chip','123456789012345'); son.ok()
    son.signup(); son.p.wait_for_selector('#dlg >> text=عزبك'); son.shot('1-farms'); son.a('sheet:newfarm'); son.p.fill('#f-name','عزبة العائلة'); t('خيار رفع بيانات التلفون', son.p.is_checked('#f-up')); son.ok()
    son.p.wait_for_function('window.ALM?.farm?.role'); son.done(); son.a('tab:camels'); t('بيانات التلفون ارتفعت للعزبة', son.has('ريمان'))
    fid=son.api('ALM.farm.id')
    def invite(role,label):
        son.a('sheet:account'); son.a('cmembers'); son.p.wait_for_selector('#dlg >> text=العائلة والأعضاء'); son.a('sheet:invite'); son.p.select_option('#f-role',role); son.p.fill('#f-label',label); son.shot('2-invite'); son.ok(); son.p.wait_for_selector('.code'); son.shot('3-code'); c=son.p.inner_text('.code'); son.a('cmembers'); son.p.wait_for_selector('#dlg >> text=دعوات تنتظر'); son.a('close'); return c
    code=invite('manager','الوالد')
    dad=P('الوالد'); dad.p.goto(U+'#join='+code); dad.p.reload(); dad.p.wait_for_selector('#dlg >> text=حساب يديد'); dad.a('sheet:signup'); dad.p.fill('#f-name','الوالد'); dad.p.fill('#f-email','dad@test.invalid'); dad.p.fill('#f-pass','pass-word-2'); dad.ok()
    dad.p.wait_for_selector('#dlg >> text=يدعوك تنضم'); dad.shot('4-join'); dad.a('cjoinok'); dad.p.wait_for_function('window.ALM?.farm?.role'); dad.done(); dad.a('tab:camels')
    t('الوالد يشوف نفس المطايا', dad.has('ريمان')); dad.shot('5-dad')
    dad.a('sheet:camel'); dad.p.fill('#f-name','شاهين'); dad.p.select_option('#f-age','إيذاع'); dad.ok(); dad.done(); son.sync(); t('إضافة الوالد توصل للمالك', son.has('شاهين'))
    # تعديل متزامن لحقلين مختلفين
    cid=son.api("AM_ID=Object.values(ALM.was.camels).find(c=>c.name=='ريمان').id")
    dad.a('back')
    for w,f,v in((son,'#f-trainer','راشد'),(dad,'#f-breed','محليات')):
        w.a('camel:'+cid); w.a('sheet:camel:'+cid); w.p.fill(f,v)
    son.ok(); dad.ok(); son.done(); dad.done(); son.sync(); dad.sync()
    t('تعديلين مختلفين في نفس الوقت يبقون الاثنين', all(x.has('راشد') and x.has('محليات') for x in(son,dad)), son.p.inner_text('#main')[:300])
    # صلاحيات الوالد
    t('الوالد ما عنده زر حذف', dad.p.locator('[data-a^="sheet:del:"]:visible').count()==0 and son.p.locator('[data-a^="sheet:del:"]:visible').count()==1)
    dad.a('sheet:account'); dad.a('cmembers'); dad.p.wait_for_selector('#dlg >> text=العائلة والأعضاء'); t('الوالد يشوف الأعضاء بدون زر دعوة', dad.p.locator('[data-a="sheet:invite"]').count()==0 and 'حمد' in dad.p.inner_text('#dlg')); dad.a('close')
    t('حتى لو نادى الخادم مباشرة ما يقدر يدعو', 'not_allowed' in str(dad.api(f"ALM.sb.rpc('create_invitation',{{p_farm:'{fid}',p_role:'manager'}}).then(r=>r.error?.message)")))
    t('ولا يحذف مطية', dad.api(f"ALM.sb.from('camels').delete().eq('farm_id','{fid}').select('id').then(r=>r.data.length)")==0)
    # بدون إنترنت
    dad.c.set_offline(True); dad.a('back'); dad.a('sheet:camel'); dad.p.fill('#f-name','عنيد'); dad.ok(); dad.p.wait_for_function("ALM.state=='offline'",timeout=9000); t('بدون إنترنت: الحالة واضحة', 'بدون إنترنت' in dad.p.inner_text('#mode')); dad.shot('6-offline')
    dad.p.wait_for_timeout(500); dad.c.set_offline(False); dad.p.reload(); dad.p.wait_for_function('window.ALM?.farm?.role'); dad.done(); son.sync(); son.a('back'); t('التعديل بدون إنترنت ينرفع بعد رجوعه', son.has('عنيد'))
    # العامل والبيطري
    wc=invite('worker','سليم'); vc=invite('vet','د. سالم')
    def join(w,c):
        w.signup(); w.p.wait_for_selector('#dlg >> text=عندي رمز'); w.p.fill('#f-code',c); w.p.click('form[data-f=cjoin] button'); w.p.wait_for_selector('#dlg >> text=يدعوك'); w.a('cjoinok'); w.p.wait_for_function('window.ALM?.farm?.role'); w.done()
    wk=P('سليم'); join(wk,wc); son.sync(); t('العامل يشوف شاشة العامل بس', wk.p.locator('#roles button').count()==1 and 'العامل' in wk.p.inner_text('#roles')); son.sync(); son.a('tab:tasks'); t('العامل انضاف في قائمة العمال', son.api("Object.values(ALM.was.workers).some(w=>w.name=='سليم')"))
    wk.a('tab:feed'); wk.a(f'ate:{cid}:all'); wk.done(); son.sync(); t('شغل العامل يوصل للمالك', son.api("Object.values(ALM.was.feeding_logs).length")==1)
    wk.a(f'ate:{cid}:weak'); wk.done(); t('أكلها ضعيف تنحفظ بدل كملت',wk.api("Object.values(ALM.was.feeding_logs).map(l=>l.am+l.noon+l.pm).join()")=='weak' and 'أكلها ضعيف' in wk.p.inner_text('#main')); son.sync(); t('وتوصل للمالك',son.api("Object.values(ALM.was.feeding_logs).map(l=>l.am+l.noon+l.pm).join()")=='weak')
    nm=son.p.evaluate(f"ALM.was.camels['{cid}'].name"); al=lambda u:u.p.evaluate("ALM_MOD.test.alerts().filter(x=>x.id.startsWith('fd')).map(x=>x.t)")
    t('تنبيه الأكل الضعيف يوصل للمالك',al(son)==[nm+': أكلها ضعيف'],al(son)); t('والعامل ما يتنبه على تسجيله',al(wk)==[])
    son.p.evaluate("(()=>{window.NN=[];const F=function(t){NN.push(t)};F.permission='granted';window.Notification=F;ServiceWorkerRegistration.prototype.showNotification=async t=>{NN.push(t)};localStorage.removeItem('almudammer-sent')})()")
    wk.a(f'ate:{cid}:part'); wk.done(); son.sync(); son.p.wait_for_timeout(400); nn=son.p.evaluate('NN'); t('ما كملت: تنبيه في الجهاز',nm+': ما كملت أكلها' in nn,nn); k=len(nn); son.sync(); son.p.wait_for_timeout(300); t('والتنبيه ما يتكرر',len(son.p.evaluate('NN'))==k)
    son.a('tab:home'); t('ويطلع في الرئيسية',nm+': ما كملت أكلها' in son.p.inner_text('#main'))
    wk.a(f'ate:{cid}:all'); wk.done(); son.sync(); t('لو انصلح التسجيل يروح التنبيه',al(son)==[],al(son))
    # قائمة المهام: التدريب الصبح والعصر
    son.a('tab:tasks'); son.a('sheet:task'); d=son.p.inner_text('#dlg'); t('مهام تدريب الصبح والعصر في القائمة',all(x in d for x in('تدريب الصبح','مسراح دورة 8 كيلو','مسراح خاري','تحفيز','تدريب العصر','مرواح دورة 6 كيلو','مشي العصر')) and d.count('تفحيم')==1,d[:400])
    son.p.locator('#dlg label',has_text='مسراح خاري').locator('input').check(); son.p.locator('#dlg label',has_text='مشي العصر').locator('input').check(); son.ok(); son.done(); wk.sync(); wk.a('tab:home'); m=wk.p.inner_text('#main'); t('والمهمتين وصلت للعامل','مسراح خاري' in m and 'مشي العصر' in m,m[:300]); wk.a('tab:feed')
    son.a('sheet:types'); son.p.locator('#dlg .card',has_text='مرواح خاري').locator('button').click(); son.a('close'); son.done(); wk.sync(); t('حذف مهمة من القائمة يوصل للكل',wk.p.evaluate("ALM.was.farm_settings.types.value.length")==15,wk.p.evaluate("JSON.stringify(ALM.was.farm_settings.types)"))
    t('العامل ما يشوف الفحوصات ولا السجل', wk.api("Promise.all(['health_reports','audit_logs','expenses'].map(t=>ALM.sb.from(t).select('id').then(r=>r.data.length)))")==[0,0,0])
    son.a('tab:camels'); son.a('sheet:labs'); day=son.api("new Date().toISOString().slice(0,10)"); son.p.fill('#f-labs',f'ريمان | {day} | WBC 20.5 | HGB 13.1'); son.ok(); son.p.wait_for_selector('#dlg >> text=الفحوصات في القائمة'); son.ok(); son.done()
    vet=P('د. سالم'); join(vet,vc); t('البيطري يشوف الفحص', vet.has('ريمان')); rid=vet.api("Object.keys(ALM.was.health_reports)[0]"); vet.a('review:'+rid); vet.p.fill('#f-name','دواء تجربة'); vet.p.fill('#f-dose','حسب البيطري'); vet.p.check('#f-vetok'); vet.p.click('button[value=ok]'); vet.done()
    wk.sync(); wk.a('tab:home'); t('العلاج المعتمد يوصل للعامل', wk.has('دواء تجربة')); wk.shot('7-worker'); wk.a('give:'+rid); wk.done(); son.sync(); t('إعطاء الدواء ينسجل عند المالك', son.api("Object.keys(ALM.was.treatment_logs).length")==1)
    t('المالك ما يقدر يعتمد بنفسه', 'vet_only' in str(son.api(f"ALM.sb.from('health_reports').update({{status:'clear'}}).eq('id','{rid}').select('id').then(r=>r.error?.message)")))
    # السجل
    son.a('sheet:account'); son.a('caudit'); son.p.wait_for_selector('#dlg h2:text-is("سجل العمليات")'); x=son.p.inner_text('#dlg'); t('السجل يعرض من سوى شو', 'د. سالم أضاف علاج' in x and 'سليم' in x, x[:300]); t('السجل بدون كلمات تقنية', not re.search('[a-z]+_[a-z]+|pending|approved',x), x[:400]); son.shot('8-audit'); son.a('close')
    # الغريب
    st=P('غريب'); st.signup(); st.p.wait_for_selector('#dlg >> text=عزبك'); st.a('sheet:newfarm'); st.p.fill('#f-name','عزبة ثانية'); t('بيانات التجربة ما تنرفع إلا باختياره', not st.p.is_checked('#f-up')); st.ok(); st.p.wait_for_function('window.ALM?.farm?.role'); st.done()
    r=st.api(f"Promise.all(ALM_MODEL.NAMES.filter(t=>t!='farms').map(t=>ALM.sb.from(t).select('id').eq('farm_id','{fid}').then(r=>r.data.length))).then(a=>a.reduce((x,y)=>x+y))"); t('الغريب ما يشوف ولا سطر من العزبة', r==0, r)
    st.p.evaluate(f"localStorage.setItem('almudammer-farm','{fid}')"); st.p.reload(); st.p.wait_for_timeout(2500); t('لو غير رقم العزبة في تلفونه ما يدخلها', 'ريمان' not in st.p.inner_text('body') and st.api("localStorage.getItem('almudammer-farm')") is None)
    # XSS: عضو يزرع كود في رقم
    dad.api(f"ALM.sb.from('health_reports').insert({{farm_id:'{fid}',id:'xss1',camel_id:'{cid}',kind:'full',report_date:'2027-01-01',vals:[{{n:'<img src=x onerror=window.HACK=1>',v:5,u:'',lo:'<img src=x onerror=window.HACK=1>',hi:2}}]}}).select('id').then(r=>1)"); son.sync(); son.a('camel:'+cid); son.a('sub:health'); son.p.wait_for_timeout(500); t('كود مزروع من عضو ما يشتغل', son.api('window.HACK')is None)
    # حذف عضو
    son.a('sheet:account'); son.a('cmembers'); son.p.wait_for_selector('#dlg >> text=العائلة والأعضاء'); son.shot('9-members'); wid=wk.api("ALM.sb.auth.getUser().then(r=>r.data.user.id)"); son.a('sheet:mdel:'+wid); son.a('cremove:'+wid); son.p.wait_for_timeout(800); son.a('close')
    wk.api('ALM.sync(true)'); wk.p.wait_for_timeout(2600); t('المشيول يطلع من العزبة وبياناتها تنمسح من تلفونه', 'ريمان' not in wk.p.inner_text('#main') and wk.api(f"ALM_CLOUD.get('farm:{fid}')") is None)
    # تابلت
    tab=son.c.new_page(); tab.set_viewport_size({'width':1180,'height':820}); tab.goto(U); tab.wait_for_function('window.ALM?.ready'); SH and tab.screenshot(path=f'{SH}/10-tablet.png'); t('ما في سحب أفقي', all(q.evaluate('document.documentElement.scrollWidth<=innerWidth') for q in(son.p,dad.p,tab)))
    # نقل الملكية: المالك يطلب، الوالد يوافق، والأدوار تنقلب
    did=dad.api("ALM.sb.auth.getUser().then(r=>r.data.user.id)"); son.a('sheet:account'); son.a('cmembers'); son.p.wait_for_selector('#dlg >> text=العائلة والأعضاء'); son.a('sheet:mowner:'+did); son.a('ctransfer:'+did); son.p.wait_for_timeout(1000); son.a('close')
    dad.p.reload(); dad.p.wait_for_selector('#dlg >> text=طلب نقل ملكية',timeout=9000); dad.shot('11-transfer'); dad.a('ctyes'); dad.p.wait_for_function("ALM.farm?.role=='owner'",timeout=9000); dad.p.evaluate("document.querySelector('#dlg')?.close?.()"); dad.done()
    son.p.reload(); son.p.wait_for_function("ALM?.farm?.role=='manager'",timeout=9000); son.done(); t('نقل الملكية: الوالد مالك والولد عائلة', True)
    son.a('sheet:account'); son.a('cmembers'); son.p.wait_for_selector('#dlg >> text=العائلة والأعضاء'); t('المالك السابق ما عنده زر دعوة', son.p.locator('[data-a="sheet:invite"]').count()==0); son.a('close')
    # خروج
    dad.a('sheet:account'); dad.a('sheet:signout'); dad.a('csignout'); dad.p.wait_for_timeout(1500); t('بعد الخروج بيانات العزبة ما تبقى في التلفون', dad.api(f"ALM_CLOUD.get('farm:{fid}')") is None and 'شاهين' not in dad.p.inner_text('#main'))
    dad.a('sheet:account'); dad.a('sheet:login'); dad.p.fill('#f-email','dad@test.invalid'); dad.p.fill('#f-pass','wrong-pass'); dad.ok(); dad.p.wait_for_selector('#cerr:visible'); dad.p.fill('#f-pass','pass-word-2'); dad.ok(); dad.p.wait_for_function('window.ALM?.farm?.role'); dad.done(); dad.a('tab:camels'); t('الوالد يدخل مرة ثانية ويشوف بياناته', dad.has('شاهين'))
    son.p.evaluate("localStorage.getItem('hejin-proto-1')"); t('بيانات التلفون الأصلية باقية', 'ريمان' in son.api("localStorage.getItem('hejin-proto-1')"))
    t('ما في أخطاء في الصفحات', not errs, errs[:4])
print(f'\nنجح {ok[0]}، فشل {ok[1]}'); sys.exit(1 if ok[1] else 0)
