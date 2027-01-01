"""اختبار الأقسام بكل الأدوار على القاعدة: المالك، المضمّر، البيطري، العامل. التشغيل: tests/stack.sh ثم python3 tests/modules.py"""
import re,sys,io,zipfile,datetime
from playwright.sync_api import sync_playwright
U='http://localhost:8130/almudammer/'; ok=[0,0]; SH=sys.argv[1] if len(sys.argv)>1 else None
T=datetime.date.today(); D=lambda n:(T+datetime.timedelta(n)).isoformat()
def t(n,c,got=''):
    ok[0 if c else 1]+=1; print(('نجح  ' if c else 'فشل  ')+n+('' if c else f'   <-- {str(got)[:400]}'),flush=True)
with sync_playwright() as p:
    b=p.chromium.launch(); errs=[]
    class P:
        def __init__(s,name,w=390,h=844):
            s.n=name; s.c=b.new_context(viewport={'width':w,'height':h},bypass_csp=True,accept_downloads=True); s.p=s.c.new_page(); s.p.set_default_timeout(8000); s.p.on('pageerror',lambda e:errs.append(name+': '+str(e))); s.p.goto(U)
        def a(s,x): s.p.locator(f'[data-a="{x}"]:visible').last.click()
        def save(s): s.p.click('#dlg form button:not([type=button])')
        def f(s,**k):
            for n,v in k.items():
                e=s.p.locator(f'#dlg [name="{n}"]').first; tag=e.evaluate('e=>e.tagName'); ty=e.get_attribute('type')
                if ty=='checkbox': e.set_checked(v) if isinstance(v,bool) else s.p.check(f'#dlg [name="{n}"][value="{v}"]')
                elif tag=='SELECT': e.select_option(v)
                else: e.fill(str(v))
        def main(s): return s.p.inner_text('#main')
        def done(s): s.p.wait_for_function("!ALM.busy&&ALM.state=='ok'&&!ALM_MODEL.diff(ALM.base,ALM.local()).length",timeout=12000)
        def sync(s): s.p.evaluate('ALM.sync(true).then(()=>1)'); s.p.wait_for_function('!ALM.busy')
        def shot(s,n,full=False): SH and s.p.screenshot(path=f'{SH}/{n}.png',full_page=full)
        def sec(s,k): s.a('tab:more'); s.a('sec:'+k)
        def cnt(s,tb): return s.p.evaluate(f"Object.keys(ALM.was.{tb}).length")
        def signup(s): s.a('sheet:account'); s.a('sheet:signup'); s.f(name=s.n,email=f'm{abs(hash(s.n))}@test.invalid'); s.p.fill('#f-pass','pass-word-1'); s.save(); s.p.wait_for_selector('#dlg >> text=عندي رمز')
        def join(s,c): s.signup(); s.p.fill('#f-code',c); s.p.click('form[data-f=cjoin] button'); s.p.wait_for_selector('#dlg >> text=يدعوك'); s.a('cjoinok'); s.p.wait_for_function('window.ALM?.farm?.role'); s.done()
        def wide(s): return s.p.evaluate('document.documentElement.scrollWidth<=innerWidth&&document.getElementById("main").scrollWidth<=document.getElementById("main").clientWidth+1')
    o=P('المالك'); o.signup(); o.a('sheet:newfarm'); o.f(name='عزبة الأقسام',up=False); o.save(); o.p.wait_for_function('window.ALM?.farm?.role'); o.done()
    # المطايا
    for n,age,tr in(('ريمان','لقايا','راشد'),('شاهين','ثنايا','خلفان')):
        o.a('tab:camels'); o.a('sheet:camel'); o.f(name=n,tag='T'+str(len(n)),age=age,trainer=tr,own='حمد',lvl='متوسطة',sex='قعود' if n=='شاهين' else 'بكرة'); o.save(); o.p.wait_for_timeout(200)
    o.done(); t('ملف المطية: الرقم والمالك والمستوى في القاعدة',o.p.evaluate("Object.values(ALM.was.camels).every(c=>c.tag&&c.owner_name=='حمد'&&c.level=='متوسطة')"))
    ids=dict(o.p.evaluate("Object.values(ALM.was.camels).map(c=>[c.name,c.id])")); R,SHn=ids['ريمان'],ids['شاهين']
    o.a('tab:camels'); o.p.fill('#m-q','خلفان'); t('البحث بالمضمّر',o.p.locator('#mlist .item').count()==1); o.p.fill('#m-q',''); o.p.click('#main summary'); o.p.select_option('#m-fsex','بكرة'); t('فلتر الجنس',o.p.locator('#mlist .item').count()==1 and 'ريمان' in o.p.inner_text('#mlist')); o.p.select_option('#m-fsex','')
    # الدعوات لكل دور
    def inv(r):
        o.a('sheet:account'); o.a('cmembers'); o.p.wait_for_selector('#dlg >> text=العائلة والأعضاء'); o.a('sheet:invite'); o.f(role=r,label=r); o.save(); o.p.wait_for_selector('.code'); c=o.p.inner_text('.code'); o.a('cmembers'); o.p.wait_for_selector('#dlg >> text=دعوات تنتظر'); o.a('close'); return c
    C={r:inv(r) for r in('trainer','vet','worker')}
    tr=P('راشد',820,1180); tr.join(C['trainer']); vt=P('د. سالم'); vt.join(C['vet']); wk=P('سليم'); wk.join(C['worker']); o.sync()
    t('كل الأدوار انضمت',o.p.evaluate("ALM.members(ALM.farm.id).then(m=>m.map(x=>x.role).sort().join())")=='owner,trainer,vet,worker')
    # التدريب: المضمّر
    tr.a('tab:train'); tr.a('t1:prog'); tr.a('rec:program'); dw=6; tr.f(name='برنامج اللقايا',age_class='لقايا',level='متوسطة',start_on=D(-5)); tr.p.fill(f'[name=d{dw}t]','مشراد'); tr.p.fill(f'[name=d{dw}k]','4'); tr.p.fill(f'[name=d{dw}m]','12'); tr.p.fill('[name=p6t]','مرواح خاري'); tr.p.fill('[name=p6m]','40'); tr.p.fill('[name=p13t]','مشي العصر'); t('14 يوم، كل يوم صبح وعصر',tr.p.locator('#dlg .days input[list]').count()==28); t('خيارات كل فترة لها',tr.p.evaluate("(()=>{const o=i=>[...document.getElementById(i).options].map(x=>x.value),a=o('dl-d'),b=o('dl-p');return a.includes('مسراح خاري')&&!a.includes('مرواح خاري')&&b.includes('مرواح خاري')&&!b.includes('مسراح خاري')&&b.includes('مركاض')})()"))
    tr.f(start_on=D(-4)); tr.p.dispatch_event('#f-start_on','change'); l1=tr.p.inner_text('#p-day1'); tr.f(start_on=D(-5)); tr.p.dispatch_event('#f-start_on','change'); t('التواريخ تتبع البداية',l1!=tr.p.inner_text('#p-day1')); tr.p.locator('#p-end').scroll_into_view_if_needed(); tr.p.set_viewport_size({'width':360,'height':800}); tr.p.locator('#p-end').scroll_into_view_if_needed(); tr.p.locator('#p-day6').scroll_into_view_if_needed(); t('ما في شي طالع عن الشاشة',tr.p.evaluate("document.getElementById('dlg').scrollWidth<=document.getElementById('dlg').clientWidth")); tr.shot('p-form'); tr.p.set_viewport_size({'width':820,'height':1180}); tr.save(); tr.done()
    pr=tr.p.evaluate("Object.values(ALM.was.training_programs)[0]"); t('المدة 14 يوم والأسبوعين ما يتكررون',pr['end_on']==D(8) and sorted(pr['days'])==['d6','p13','p6'],pr)
    t('كل تمرين في يومه بس',tr.p.evaluate("(()=>{const p=Object.values(ALM.was.training_programs)[0],a=[];for(let i=-7;i<25;i++){for(const k of 'dp'){const d=ALM_MOD.test.planOn(p,ALM_MOD.test.addD(p.start_on,i),k);if(d)a.push(k+(i+1))}}return a.join()})()")=='d6,p6,p13'); tr.shot('p-list')
    tr.a('t1:today'); t('برنامج اليوم يطلع للمطية المطابقة بس','ريمان' in tr.main() and 'شاهين' not in tr.main(),tr.main()); tr.shot('m1-train')
    pid=tr.p.evaluate("Object.keys(ALM.was.training_programs)[0]"); tr.a(f'logplan:{pid}:{R}:d'); t('التمرين ينعبى من البرنامج',tr.p.input_value('#f-type')=='مشراد' and tr.p.input_value('#f-seconds')=='12:00'); tr.f(effort='3',performance='4',seconds='11:30',note='ماشية زين'); tr.save(); tr.done(); t('انسجل تمرين الصبح والعصر باقي',tr.main().count('انسجل ✓')==1 and tr.p.locator(f'[data-a="logplan:{pid}:{R}:p"]').count()==1 and tr.p.locator(f'[data-a="logplan:{pid}:{R}:d"]').count()==0,tr.main()); tr.shot('p-today')
    tr.a('rec:session'); tr.p.check(f'#dlg [name=camel_id][value="{R}"]'); tr.p.check(f'#dlg [name=camel_id][value="{SHn}"]'); tr.f(done_on=D(-40),type='مفحام الطول',km='6',seconds='12:00',effort='4',performance='3'); tr.save(); tr.done(); t('تمرين جماعي يسجل لكل مطية',tr.cnt('training_sessions')==3)
    tr.a('rec:session'); tr.p.check(f'#dlg [name=camel_id][value="{SHn}"]'); tr.f(type='مشراد',km='5',seconds='abc'); tr.save(); t('مدة غلط تنرفض',tr.p.is_visible('#rerr')); tr.f(seconds='15:00',fatigue=True,rest_until=D(2)); tr.save(); tr.done()
    tr.a('t1:ready'); m=tr.main(); t('الجاهزية تعرض الراحة كمانع','راحة لين' in m); tr.a(f'rate:{R}'); tr.f(performance='5',note='زينة'); tr.save(); tr.done(); t('تقييم المضمّر ينحفظ','جاهزة' in tr.main()); tr.shot('m2-ready')
    tr.a('t1:log'); tr.p.select_option('#m-tc',R); t('مقارنة الأداء والرسم','آخر 30 يوم' in tr.main() and tr.p.locator('svg.ln circle.hit').count()==2,tr.main()); tr.shot('m3-log')
    t('المضمّر ما يشوف الحسابات ولا العمال',tr.p.evaluate("Promise.all(['expenses','worker_files','attendance'].map(t=>ALM.sb.from(t).select('id').then(r=>r.data.length)))")==[0,0,0] and (tr.a('tab:more') or tr.p.locator('[data-a="sec:money"]').count()==0))
    # السباقات
    o.sync(); o.sec('races'); o.a('raced'); o.f(c=R,ev='سباق المحليات',date=D(-10),track='الوثبة',heat='3',km='6',time='9:30',pos='2',tr='راشد',prize='5000'); o.save(); o.done()
    o.a('raced'); o.f(c=R,ev='سباق الموسم',date=D(12),track='المرموم',km='6'); o.save(); o.done(); m=o.main(); t('السباقات: مركز وجائزة وسرعة وموسم','المركز 2' in m and '5,000' in m and 'كم/س' in m and 'موسم' in m,m); t('الجائزة تنزل إيراد',o.p.evaluate("Object.values(ALM.was.expenses).some(x=>x.kind=='income'&&x.amount==5000)")); o.shot('m4-races')
    # الطب: البيطري
    vt.sync(); vt.sec('med'); vt.a('rec:medical'); vt.f(camel_id=R,kind='allergy',title='بنسلين'); vt.save(); vt.done(); vt.a('rec:medical'); vt.f(camel_id=R,kind='diagnosis',title='تشخيص اختبار',body='تفاصيل',follow_on=D(1)); vt.save(); vt.done()
    t('التشخيص باسم البيطري',vt.p.evaluate("Object.values(ALM.was.medical_records).find(m=>m.kind=='diagnosis').doctor")=='د. سالم'); vt.a('t2:drug'); vt.a('rec:drug'); vt.a(f'recfor:drug:{R}'); t('نموذج الدواء يعرض الحساسية والسباق','بنسلين' in vt.p.inner_text('#dlg') and 'سباق' in vt.p.inner_text('#dlg')); vt.shot('m5-drug')
    vt.f(name='دواء اختبار',dose='حسب الطبيب',route='في العضل',times='2',days='3',withdraw_until=D(20)); vt.save(); t('ما ينحفظ بدون تأكيد الكشف','كشفت' in vt.p.inner_text('#rerr')); vt.f(ok=True); vt.save(); t('فترة السحب لازم لها مصدر','مصدر' in vt.p.inner_text('#rerr')); vt.f(withdraw_source='نشرة الدواء'); vt.save(); vt.done()
    vt.a('rec:medical'); vt.f(camel_id=SHn,kind='clearance',title='فحص قبل السباق',status='unfit'); vt.save(); vt.done()
    vt.a('t2:ai'); vt.p.select_option('#m-mc',R); m=vt.main(); t('مساعد التحليل: ملخص ونقاط مراجعة بدون تشخيص','بنسلين' in m and 'تخلص بعد السباق' in m and 'مب تشخيص' in m,m); vt.shot('m6-ai')
    o.sync(); o.a('tab:home'); m=o.main(); t('تنبيه فترة السحب يوصل للمالك','فترة السحب تخلص بعد السباق' in m,m); o.a('sec:alerts'); o.shot('m7-alerts')
    o.sec('med'); o.a('t2:drug'); t('المالك ما عنده زر كتابة دواء',o.p.locator('[data-a="rec:drug"]').count()==0 and 'دواء اختبار' in o.main()); t('حتى مباشرة ما يقدر',o.p.evaluate(f"ALM.sb.from('medications').update({{dose:'x'}}).eq('camel_id','{R}').select('id').then(r=>r.data?.length||0)")==0)
    o.a('t2:open'); o.a('rec:medical'); t('المالك ما يختار تشخيص',o.p.locator('#dlg option[value=diagnosis]').count()==0); o.p.set_input_files('#f-pics','icons/icon-192.png'); o.f(camel_id=SHn,kind='imaging',title='أشعة الرجل'); o.save(); o.p.wait_for_function("Object.values(ALM.was.medical_records).some(m=>m.kind=='imaging'&&m.photo_ids.length)"); o.done(); vt.sync(); vt.a('t2:open'); vt.p.wait_for_timeout(300); t('صورة الأشعة توصل للبيطري','أشعة الرجل' in vt.main() and vt.p.locator('#main .ph img').count()==1)
    # العامل
    wk.sync(); wk.a('tab:home'); m=wk.main(); t('الدواء يطلع للعامل بجرعته','دواء اختبار' in m and 'حسب الطبيب' in m); mid=wk.p.evaluate("Object.keys(ALM.was.medications)[0]"); wk.a('mgive:'+mid); wk.done(); vt.sync(); vt.a('t2:drug'); t('إعطاء العامل يوصل للبيطري','1 من 2' in vt.main()); wk.shot('m8-worker')
    wk.a('tab:more'); t('أقسام العامل محدودة',all(wk.p.locator(f'[data-a="sec:{x}"]').count()==0 for x in('money','stock','staff','med','rep')))
    # التغذية
    o.sec('food'); o.a('sheet:mt'); o.f(am='02:00',no='17:00',pm='15:00'); o.save(); o.done(); t('مواعيد الوجبات تنحفظ','02:00' in o.main()); o.a('feedlog'); o.a('ateall'); o.p.evaluate(f"document.querySelector('[data-a=\"meal:w\"]').click()"); o.p.fill(f'#wt{R}','30'); o.p.press(f'#wt{R}','Enter'); o.done(); o.sec('food'); m=o.main(); t('استهلاك الأكل والماء','كجم' in m and 'الماء' in m and 'جت' in m,m); o.shot('m9-food')
    # المخزون والحسابات
    o.sec('stock'); o.a('rec:stock'); o.f(name='شعير',category='أعلاف',unit='كجم',quantity='100',low_at='80',price='2',expires_on=D(20)); o.save(); o.done(); it=o.p.evaluate("Object.keys(ALM.was.inventory_items)[0]")
    o.a(f'mv:{it}:out'); o.f(qty='500'); o.save(); t('ما ينصرف أكثر من الموجود','الموجود 100' in o.p.inner_text('#rerr')); o.f(qty='30',camel_id=R); o.save(); o.done(); m=o.main(); t('الرصيد ينقص ويطلع تنبيه الحد','70' in m and 'وصل حد الطلب' in m,m)
    o.a(f'mv:{it}:in'); o.f(qty='50',cost='110',bill=True); o.save(); o.done(); t('الدخول يزيد الرصيد وينزل في المصاريف','120' in o.main() and o.p.evaluate("Object.values(ALM.was.expenses).some(x=>x.amount==110&&x.category=='أعلاف')")); o.shot('m10-stock')
    o.sec('staff'); w=o.p.evaluate("Object.keys(ALM.was.workers)[0]"); o.a('rec:staff:'+w); o.f(job='عامل عزبة',phone='0500000000'); o.save(); o.done(); o.a('rec:salary:'+w); o.f(salary='1500'); o.save(); o.done(); o.a(f'att:{w}:{D(0)}:present'); o.p.locator('[data-at$="at_in"]').fill('05:00'); o.p.locator('[data-at$="at_in"]').dispatch_event('change'); o.done(); t('الحضور والملف في القاعدة',o.p.evaluate("Object.values(ALM.was.attendance)[0].at_in")=='05:00' and o.cnt('worker_files')==1); o.shot('m11-staff')
    o.sec('money'); o.a('sheet:pay'); o.save(); o.done(); o.a('rec:money'); o.f(amount='250.5',category='صيانة',camel_id=R); o.save(); o.done(); m=o.main(); t('الحسابات: رواتب ومصاريف وصافي','1,860.5' in m and ('3,139.5' if D(-10)[:7]==D(0)[:7] else '-1,860.5') in m,m); o.a('sheet:pay'); t('الراتب ما ينسجل مرتين','انسجل من قبل' in o.p.inner_text('#dlg')); o.a('close'); o.shot('m12-money',)
    # ملف المطية والسجل
    o.a('tab:camels'); o.a('camel:'+R); o.a('sub:cost'); t('تكلفة المطية: مباشر ومخزون','310.5' in o.main(),o.main()); o.a('sub:log'); m=o.main(); t('السجل التاريخي يجمع كل شي',all(x in m for x in('تمرين','سباق','علاج','تشخيص','مصروف')),m); o.a('sub:train'); o.a(f'meas:{R}'); o.f(height_cm='190',girth_cm='180'); o.save(); o.done(); t('القياسات','190' in o.main()); o.shot('m13-camel')
    # التقارير
    o.sec('rep')
    for k in('farm','train','race','health','food','money','cost','staff','stock'):
        o.a('rk:'+k); o.p.select_option('#m-rp','a'); t('تقرير '+k,o.p.locator('#main .mx.rep td').count()>0 and 'undefined' not in o.main() and 'NaN' not in o.main(),o.main())
    o.a('rk:money'); o.shot('m14-report')
    with o.p.expect_download() as d: o.a('xls')
    d.value.save_as('/tmp/rep.xlsx'); import openpyxl; wb=openpyxl.load_workbook('/tmp/rep.xlsx'); t('ملف Excel يفتح وفيه الأرقام',wb.sheetnames[0]=='الملخص' and wb['الملخص']['B2'].value==1860.5 and wb['الملخص'].sheet_view.rightToLeft,wb.sheetnames)
    o.p.evaluate("window.print=()=>{window.PR=1}"); o.a('pdf'); o.p.pdf(path='/tmp/rep.pdf'); t('الطباعة تجهز التقرير',o.p.evaluate('PR')==1)
    # البحث
    o.a('tab:home'); o.a('sheet:find'); o.p.fill('#m-find','شعير'); t('البحث العام يلقى المخزون','مخزون' in o.p.inner_text('#found')); o.a('close'); o.shot('m15-home'); 
    # تخصيص الصلاحيات
    o.a('sheet:account'); o.a('cmembers'); o.p.wait_for_selector('[data-a=cperms]'); o.a('cperms'); o.p.wait_for_selector('#dlg h2:text-is("صلاحيات الأدوار")'); o.a('cprole:worker'); o.p.check('[data-perm="inventory.read"]'); o.p.wait_for_timeout(900); o.shot('m16-perms'); t('القيود الأساسية ما تطلع للتغيير',o.p.locator('[data-perm="treatments.approve"],[data-perm="members.manage"]').count()==0); o.a('cmembers'); o.a('close')
    wk.p.evaluate('ALM.sync(true).then(()=>1)'); wk.p.wait_for_timeout(2800); wk.p.wait_for_function('window.ALM?.ready'); wk.done(); wk.a('tab:more'); t('العامل صار يشوف المخزون بعد ما فتحه المالك',wk.p.locator('[data-a="sec:stock"]').count()==1); wk.a('sec:stock'); t('يشوف بدون ما يصرف','شعير' in wk.main() and wk.p.locator('[data-a^="mv:"]').count()==0)
    # الراتب منفصل عن إدارة العمال، والأرشفة، ورصيد من جهازين
    dad=P('الوالد'); C['manager']=inv('manager'); dad.join(C['manager']); dad.sec('staff'); t('العائلة تشوف الراتب افتراضياً','1,500' in dad.main())
    o.p.evaluate("ALM.rpc('set_role_permission',{p_farm:ALM.farm.id,p_role:'manager',p_permission:'payroll.read',p_allowed:false}).then(()=>1)"); dad.p.evaluate('ALM.sync(true).then(()=>1)'); dad.p.wait_for_timeout(2800); dad.p.wait_for_function('window.ALM?.ready'); dad.done(); dad.sec('staff'); t('بعد ما نقفل الرواتب: تدير العمال بدون رواتب','1,500' not in dad.main() and dad.p.locator('[data-a^="att:"]').count()>0 and dad.cnt('worker_pay')==0); dad.sec('money'); t('وسطر الراتب ما يطلع في الحسابات','رواتب' not in dad.p.inner_text('#main .grid') if dad.p.locator('#main .grid').count() else True)
    o.sync(); dad.sync(); dad.sec('stock'); o.sec('stock'); q0=o.p.evaluate(f"ALM_MOD.test.stockQty({{id:'{it}',...Object.values(ALM.was.inventory_items)[0]}})")
    dad.c.set_offline(True); dad.a(f'mv:{it}:out'); dad.f(qty=str(q0)); dad.save(); o.a(f'mv:{it}:out'); o.f(qty='100'); o.save(); o.done(); dad.c.set_offline(False); dad.p.evaluate('ALM.sync(true).then(()=>1)'); dad.p.wait_for_function('!ALM.busy'); dad.p.wait_for_timeout(300); t('جهازين يصرفون نفس الرصيد: الثاني ينرفض برسالة واضحة','المخزون ما يكفي' in dad.p.inner_text('#toast'),dad.p.inner_text('#toast')); dad.done(); dad.sec('stock'); t('والرصيد عند الاثنين صح',f'{q0-100:g}' in dad.main() and f'{q0-100:g}' in o.main(),dad.main()[:300])
    o.a('rec:stock:'+it); o.a('recask'); o.a('recdel'); o.done(); t('الصنف ينأرشف وحركاته باقية','شعير' not in o.p.inner_text('#main .grid') and o.cnt('inventory_moves')>=3); o.a('ia'); o.a('unarch:'+it); o.done(); t('ويرجع من الأرشيف','شعير' in o.main())
    o.a('sheet:account'); o.a('close'); o.sec('staff'); o.a('sheet:workers'); o.a('delworker:'+w); o.a('close'); o.done(); t('حذف العامل يخلي حضوره وراتبه',o.cnt('attendance')==1 and o.cnt('worker_pay')==1 and o.p.evaluate(f"ALM.was.workers['{w}'].active")==False)
    # الحذف
    o.sync(); o.sec('med'); o.a('t2:open'); rid=o.p.evaluate("Object.entries(ALM.was.medical_records).find(x=>x[1].kind=='imaging')[0]"); o.a('rec:medical:'+rid); o.a('recask'); o.a('recdel'); o.done(); vt.sync(); t('الحذف يوصل للكل',vt.p.evaluate("!Object.values(ALM.was.medical_records).some(m=>m.kind=='imaging')"))
    # بدون إنترنت
    tr.c.set_offline(True); tr.a('tab:train'); tr.a('rec:session'); tr.p.check(f'#dlg [name=camel_id][value="{R}"]'); tr.f(type='مركاض',km='2',seconds='5:00'); tr.save(); tr.p.wait_for_function("ALM.state=='offline'"); tr.p.wait_for_timeout(500); tr.c.set_offline(False); tr.p.reload(); tr.p.wait_for_function('window.ALM?.farm?.role'); tr.done(); o.sync(); t('تمرين بدون إنترنت ينرفع',o.p.evaluate("Object.values(ALM.was.training_sessions).some(s=>s.type=='مركاض')"))
    # المقاسات
    for u,w in((o,360),(o,1180),(tr,820),(vt,390),(wk,360)):
        u.p.set_viewport_size({'width':w,'height':800}); bad=[]
        for k in [x for x in u.p.evaluate("[...(ALM_MOD&&['train','races','med','food','staff','stock','money','rep','alerts','ask','farm'])]")]:
            u.a('tab:more')
            if u.p.locator(f'[data-a="sec:{k}"]:visible').count(): u.a('sec:'+k); u.p.wait_for_timeout(30); u.wide() or bad.append(k)
        for k in('home','camels'): u.a('tab:'+k); u.wide() or bad.append(k)
        t(f'{u.n} على عرض {w}: ما في شي طالع عن الشاشة',not bad,bad)
        if w==1180: u.a('tab:home'); u.shot('m17-tablet'); u.sec('stock'); u.shot('m18-tablet-stock')
    t('ما في أخطاء في الصفحات',not errs,errs[:5])
print(f'\nنجح {ok[0]}، فشل {ok[1]}'); sys.exit(1 if ok[1] else 0)
