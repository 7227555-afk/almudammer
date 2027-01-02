"""الشات والأوامر والملاحظات بين المالك وعاملين والبيطري. التشغيل: tests/stack.sh ثم python3 tests/chat.py"""
import sys
from playwright.sync_api import sync_playwright
U='http://localhost:8130/almudammer/'; ok=[0,0]; SH=sys.argv[1] if len(sys.argv)>1 else None
def t(n,c,got=''):
    ok[0 if c else 1]+=1; print(('نجح  ' if c else 'فشل  ')+n+('' if c else f'   <-- {str(got)[:500]}'),flush=True)
with sync_playwright() as p:
    b=p.chromium.launch(args=['--use-fake-device-for-media-stream','--use-fake-ui-for-media-stream','--autoplay-policy=no-user-gesture-required']); errs=[]
    class P:
        def __init__(s,name,w=390,h=844,csp=True):
            s.n=name; s.c=b.new_context(viewport={'width':w,'height':h},bypass_csp=csp,permissions=['microphone']); s.p=s.c.new_page(); s.p.set_default_timeout(9000); s.p.on('pageerror',lambda e:errs.append(name+': '+str(e))); s.p.on('console',lambda m:errs.append(name+': '+m.text) if m.type=='error' and 'Failed to load' not in m.text and 'ERR_INTERNET' not in m.text else None); s.p.goto(U)
        def a(s,x): s.p.locator(f'[data-a="{x}"]:visible').last.click()
        def main(s): return s.p.inner_text('#main')
        def ev(s,j,*a): return s.p.evaluate(j,*a)
        def sync(s): s.ev('ALM.sync(true).then(()=>1)'); s.p.wait_for_function('!ALM.busy'); s.ev('ALM_CHAT.test.sync().then(()=>ALM_CHAT.test.sync()).then(()=>1)'); s.p.wait_for_timeout(150)
        def shot(s,n): SH and s.p.screenshot(path=f'{SH}/{n}.png')
        def okf(s): s.p.click('#dlg form button:not([type=button])')
        def join(s,code):
            s.p.goto(U+'#join='+code); s.p.reload(); s.p.wait_for_selector('#dlg >> text=حساب يديد'); s.a('sheet:signup'); s.p.fill('#f-name',s.n); s.p.fill('#f-email',f'c{abs(hash(s.n))}@test.invalid'); s.p.fill('#f-pass','pass-word-1'); s.okf(); s.p.wait_for_selector('#dlg >> text=يدعوك تنضم'); s.a('cjoinok'); s.p.wait_for_function('window.ALM_CHAT?.test.C'); s.sync()
        def rec(s,ms=1700): s.p.wait_for_selector('#rect'); s.p.wait_for_timeout(ms); s.a('chrecok'); s.p.wait_for_timeout(500)
    o=P('المالك'); o.a('sheet:account'); o.a('sheet:signup'); o.p.fill('#f-name','المالك'); o.p.fill('#f-email','co@test.invalid'); o.p.fill('#f-pass','pass-word-1'); o.okf(); o.p.wait_for_selector('#dlg >> text=عزبك'); o.a('sheet:newfarm'); o.p.fill('#f-name','عزبة الشات'); o.okf() if not o.p.is_checked('#f-up') else None
    o.p.wait_for_function('window.ALM_CHAT?.test.C')
    for n in('ريمان','شاهين'): o.a('tab:camels'); o.a('sheet:camel'); o.p.fill('#f-name',n); o.p.select_option('#f-age','لقايا'); o.okf()
    o.sync(); R=o.ev("ALM.was?Object.entries(ALM.was.camels).find(x=>x[1].name=='ريمان')[0]:0")
    inv=lambda r: o.ev("r=>ALM.rpc('create_invitation',{p_farm:ALM.farm.id,p_role:r,p_label:''}).then(x=>x[0].code)",r)
    w=P('راجو',360,760); w.join(inv('worker')); w2=P('كريم'); w2.join(inv('worker')); v=P('د. سالم'); v.join(inv('vet'))
    W,W2,VT=[x.ev('ALM_CHAT.test.C&&ALM.user().then(u=>u.id)') for x in(w,w2,v)]
    for _ in range(6): o.sync()
    # شاشة العامل
    w.a('tab:chat'); t('العامل يختار لغته أول مرة',w.p.locator('[data-a^="chlang:"]').count()==4); w.a('chlang:hi'); t('الأزرار بالهندي','बोलो' in w.main() and 'ख़बर दो' in w.main(),w.main())
    # أمر من المالك
    o.a('tab:more'); o.a('sec:chat'); t('المالك يشوف العمال والبيطري',all(x in o.main() for x in('راجو','كريم','د. سالم')),o.main()); o.shot('c-list')
    o.a('chopen:'+W); o.a('sheet:chcmd'); o.a('chcmdsend:wash'); t('الأمر يحتاج مطية','اختر المطية' in o.p.inner_text('#toast')); o.p.select_option('#ch-cam2',R); o.a('chcmdsend:m8'); o.sync(); w.sync()
    m=w.main(); t('العامل يشوف الأمر بلغته واسم المطية','8 किलोमीटर' in m and 'ريمان' in m,m); w.shot('c-worker')
    t('ما ينحسب مسموع قبل ما يضغط',o.ev("Object.values(ALM_CHAT.test.C.msgs)[0].heard_at")==None)
    M=w.ev("Object.keys(ALM_CHAT.test.C.msgs)[0]"); w.a('chplay:'+M); w.sync(); o.sync(); t('المالك يشوف إنه سمعها','سمعها' in o.main(),o.main())
    w.a(f'chans:{M}:done'); w.sync(); o.sync(); t('جواب تم يوصل','ردّ: تم' in o.main(),o.main())
    # أصوات الأوامر
    o.a('chback'); o.a('sheet:chphr'); o.a('chphrec:wash'); o.rec(); o.p.wait_for_selector('#phl'); t('تسجيل صوت الأمر',o.ev("Object.keys(ALM_CHAT.test.C.phr).join()")=='ur|wash'); o.shot('c-phrases'); o.a('close')
    for _ in range(6): w.sync()
    o.a('chopen:'+W); o.p.select_option('#ch-cam',R); o.a('sheet:chcmd'); o.a('chcmdsend:wash'); o.sync(); w.sync(); M2=w.ev("Object.values(ALM_CHAT.test.C.msgs).find(m=>m.code=='wash').id")
    w.ev("(()=>{window.PL=[];const pp=HTMLMediaElement.prototype.play;HTMLMediaElement.prototype.play=function(){PL.push(this.src.slice(0,22));return pp.call(this)}})()"); w.a('chplay:'+M2); w.p.wait_for_timeout(500); t('العامل يسمع الصوت المسجل',any(x.startswith('data:audio/') and 'wav' not in x for x in w.ev('PL')),w.ev('PL'))
    # دواء
    o.a('sheet:chcmd'); o.a('chcmdsend:med'); t('بدون وصفة: ما في أمر دواء','ما في وصفة شغالة' in o.p.inner_text('#dlg')); o.a('close') if o.p.locator('#dlg [data-a="close"]').count() else o.p.keyboard.press('Escape')
    # العامل يرسل صوت وصورة وبلاغ
    w.a('chmic'); w.p.wait_for_selector('#rect'); w.shot('c-rec'); w.rec(); w.sync(); o.sync(); vm=o.ev("Object.values(ALM_CHAT.test.C.msgs).find(m=>m.kind=='voice')"); t('رسالة صوتية توصل للمالك',bool(vm),vm); o.a('chplay:'+vm['id']); o.p.wait_for_timeout(700); o.sync(); w.sync(); t('والعامل يشوف إنها انسمعت',bool(w.ev(f"ALM_CHAT.test.C.msgs['{vm['id']}'].heard_at")))
    w.a('chmic'); w.p.wait_for_selector('#rect'); w.p.wait_for_timeout(600); w.a('close'); w.p.wait_for_timeout(500); n=w.ev("Object.values(ALM_CHAT.test.C.msgs).filter(m=>m.kind=='voice').length+ALM_CHAT.pending()"); t('إلغاء التسجيل ما يرسل شي',n==1,n)
    o.a('tab:home'); w.a('sheet:chwhich'); w.shot('c-which'); w.a('sheet:chrep:'+R); w.shot('c-report'); w.a('chrepsend:limp:'+R); w.sync(); o.sync(); o.a('tab:home'); t('بلاغ تعرج: تنبيه في الرئيسية','ريمان: تعرج' in o.main(),o.main()[:600]); o.shot('c-alert')
    w.a('sheet:chwhich'); w.a('sheet:chrep:'+R); w.a('chrepsend:weak:'+R); w.sync(); o.sync(); t('بلاغ الأكل يتسجل في الأكل',o.ev("Object.values(ALM.was.feeding_logs).some(l=>l.am=='weak'||l.pm=='weak')"))
    open('/tmp/ph.png','wb').write(__import__('base64').b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='))
    w.p.set_input_files('#chph','/tmp/ph.png'); w.p.wait_for_timeout(500); w.sync(); o.sync(); o.a('tab:more'); o.a('chopen:'+W) if o.p.locator(f'[data-a="chopen:{W}"]').count() else o.a('sec:chat'); o.p.wait_for_timeout(700); t('الصورة تطلع عند المالك',o.p.locator('#cth img.ci').count()==1); o.shot('c-owner')
    # العزل
    w2.sync(); w2.a('tab:chat'); w2.a('chlang:bn'); t('عامل ثاني ما يشوف محادثة الأول',w2.ev("Object.keys(ALM_CHAT.test.C.msgs).length")==0); t('والبنغالي يشتغل','কথা বলো' in w2.main())
    v.sync(); t('البيطري ما يشوف محادثة العامل',v.ev("Object.keys(ALM_CHAT.test.C.msgs).length")==0)
    # تحويل للبيطري، وملاحظة، ومهمة
    lm=o.ev("Object.values(ALM_CHAT.test.C.msgs).find(m=>m.code=='limp').id"); o.a('chfwd:'+lm); o.sync(); v.sync(); v.a('tab:chat'); v.p.wait_for_timeout(300); t('البلاغ يوصل للبيطري','من العامل راجو: تعرج' in v.main() and 'ريمان' in v.main(),v.main()); v.p.fill('#ch-t','بشوفها باجر'); v.p.keyboard.press('Enter'); v.sync(); v.shot('c-vet'); o.sync(); o.a('tab:home'); t('رد البيطري يوصل','د. سالم: رسالة' in o.main() and 'بشوفها باجر' in o.main(),o.main()[:500])
    t('العامل ما يشوف كلام البيطري',(w.sync(),w.ev("JSON.stringify(ALM_CHAT.test.C.msgs).includes('بشوفها')"))[1]==False)
    o.a('tab:more'); o.a('sec:chat'); o.a('chopen:'+W) if o.p.locator(f'[data-a="chopen:{W}"]:visible').count() else None; o.a('chnote:'+vm['id']); o.p.wait_for_timeout(500); o.sync(); o.a('chtask:'+lm); t('تحويل البلاغ لمهمة','تعرج' in o.p.input_value('#f-note')); o.p.keyboard.press('Escape')
    o.a('tab:more'); o.a('sec:notes') if o.p.locator('[data-a="sec:notes"]:visible').count() else (o.a('sec:'),o.a('sec:notes')); o.sync(); t('الصوت انحفظ ملاحظة','من راجو: رسالة صوتية' in o.main(),o.main()); o.a('sheet:chnadd'); o.p.select_option('#f-c',R); o.p.fill('#f-b','نشيطة اليوم'); o.okf(); o.sync(); t('ملاحظة مكتوبة','نشيطة اليوم' in o.main() and 'المالك' in o.main()); o.a('chnmic'); o.rec(); o.sync(); t('ملاحظة صوتية',o.ev('ALM_CHAT.test.C.notes.length')==3); o.shot('c-notes')
    for _ in range(6): v.sync(); w.sync()
    t('البيطري يشوف الملاحظات',v.ev('ALM_CHAT.test.C.notes.length')==3); t('والعامل لا',w.ev('ALM_CHAT.test.C.notes.length')==0)
    o.a('tab:camels'); o.a('camel:'+R); o.p.locator('#main button',has_text='الملاحظات').last.click(); t('ملاحظة المطية في ملفها','نشيطة اليوم' in o.main(),o.main()[-400:])
    nid=o.ev("ALM_CHAT.test.C.notes.find(n=>n.body=='نشيطة اليوم').id"); o.a('sheet:chndel:'+nid); o.a('chndel:'+nid); o.p.wait_for_timeout(500); t('حذف الملاحظة','نشيطة اليوم' not in o.main())
    # بدون إنترنت
    w.c.set_offline(True); w.a('chmic'); w.rec(); w.a('sheet:chwhich'); w.a('sheet:chrep:'); w.a('chrepsend:nofeed:'); w.p.wait_for_timeout(300); t('بدون إنترنت: ينتظر ويبين','⏳' in w.main() and w.ev('ALM_CHAT.pending()')>=3,w.ev('ALM_CHAT.pending()')); w.c.set_offline(False); w.p.reload(); w.p.wait_for_function('window.ALM_CHAT?.test.C'); w.sync(); w.sync(); o.sync(); t('وبعد الاتصال يوصل حتى لو انغلق التطبيق',w.ev('ALM_CHAT.pending()')==0 and o.ev("Object.values(ALM_CHAT.test.C.msgs).some(m=>m.code=='nofeed')&&Object.values(ALM_CHAT.test.C.msgs).filter(m=>m.kind=='voice').length==2"))
    # أخطاء المايك: السبب الفعلي، وتجربة ثانية بدون خيارات
    G="(n,m,all)=>{const g=navigator.mediaDevices.__proto__.getUserMedia;navigator.mediaDevices.getUserMedia=c=>all||c.audio!==true?Promise.reject(new DOMException(m,n)):g.call(navigator.mediaDevices,c)}"
    def merr(n,m,al): o.ev(f"([n,m,a])=>({G})(n,m,a)",[n,m,al]); o.a('tab:more'); o.a('sec:notes') if o.p.locator('[data-a="sec:notes"]:visible').count() else None; o.a('chnmic'); o.p.wait_for_timeout(500); return o.p.inner_text('#dlg')
    d=merr('NotAllowedError','Permission denied by system',True); t('المايك ممنوع من الجهاز: يبين السبب','الجهاز نفسه' in d and 'NotAllowedError' in d,d); o.shot('c-mic'); o.a('close')
    d=merr('NotReadableError','Could not start audio source',True); t('المايك مشغول: يبين السبب','مشغول' in d,d); o.a('close')
    d=merr('OverconstrainedError','x',False); t('الخيارات مرفوضة: يسجل بدونها',o.p.locator('#rect').count()==1,d); o.a('close'); o.p.wait_for_timeout(300)
    # الخصوصية عند الخروج
    w2.ev("ALM_CHAT.forget().then(()=>1)"); t('الخروج يمسح المحادثة من التلفون',w2.ev("ALM_CLOUD.get('chat:'+ALM.farm.id).then(x=>x===undefined)"))
    # الصوت يشتغل مع سياسة الحماية الفعلية
    c=P('حماية',csp=False); r=c.ev("fetch('index.html').then(()=>{const a=new Audio('data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA=');return a.play().then(()=>'ok').catch(e=>e.name+e.message)})"); t('سياسة الحماية تسمح بالصوت',r=='ok' or 'AbortError' in r,r)
    for s in(o,w,v): t(f'{s.n}: ما في شي طالع عن الشاشة',s.ev('document.documentElement.scrollWidth<=innerWidth'))
    t('ما في أخطاء في المتصفحات',not errs,errs); print(f'نجح {ok[0]}، فشل {ok[1]}')
