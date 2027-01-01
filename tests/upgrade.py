"""الترقية من إصدار أقدم وفيه عزبة محفوظة. الاستعمال: python3 tests/upgrade.py <رقم الإصدار القديم في git>"""
import sys,subprocess,shutil,os,time
from playwright.sync_api import sync_playwright
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W='/tmp/almudammer-stack/swap'; old=sys.argv[1]
def put(ref):
    os.makedirs(W,exist_ok=True)
    if ref: subprocess.run(f'git -C {R} archive {ref} | tar x -C {W}',shell=True,check=True)
    else: subprocess.run(f'cp -r {R}/index.html {R}/sw.js {R}/version.json {R}/js {W}/',shell=True,check=True)
put(old); srv=subprocess.Popen(['node',f'{R}/tests/server.mjs',W,'8132','3300','almudammer_e2e']); time.sleep(1); ok=[0,0]
def t(n,c,g=''): ok[0 if c else 1]+=1; print(('نجح  ' if c else 'فشل  ')+n+('' if c else f'  <-- {str(g)[:500]}'))
try:
  with sync_playwright() as p:
    b=p.chromium.launch(); errs=[]
    def pg():
        q=b.new_context(viewport={'width':390,'height':844},bypass_csp=True).new_page(); q.set_default_timeout(9000); q.on('pageerror',lambda e:errs.append(str(e))); q.goto('http://localhost:8132/almudammer/'); return q
    done=lambda q:q.wait_for_function("window.ALM?.ready&&!ALM.busy&&ALM.state=='ok'&&!ALM_MODEL.diff(ALM.base,ALM.local()).length",timeout=12000)
    A=pg(); A.click('#acc'); A.click('[data-a="sheet:signup"]'); A.fill('#f-name','حمد'); A.fill('#f-email','up@test.invalid'); A.fill('#f-pass','pass-word-1'); A.click('#dlg form button:not([type=button])'); A.click('[data-a="sheet:newfarm"]'); A.fill('#f-name','الصدارة'); A.check('#f-up'); A.click('#dlg form button:not([type=button])'); done(A)
    B=pg(); B.click('#acc'); B.click('[data-a="sheet:login"]'); B.fill('#f-email','up@test.invalid'); B.fill('#f-pass','pass-word-1'); B.click('#dlg form button:not([type=button])'); done(B)
    t('النسخة القديمة تشتغل على القاعدة اليديدة',B.evaluate("Object.keys(ALM.was.camels).length")==5)
    audit=lambda:int(subprocess.run(['psql','-d','almudammer_e2e','-Atc',"select count(*) from audit_logs where farm_id in (select id from farms where name='الصدارة')"],capture_output=True,text=True).stdout)
    n=audit(); put(None); A.reload(); A.wait_for_timeout(1500); A.reload(); done(A); A.wait_for_function("ALM_MODEL.NAMES.includes('worker_pay')")
    t('الترقية ما تغير ولا سجل',audit()==n,(n,audit())); t('المطايا والفحوصات والسباقات باقية',A.evaluate("[Object.keys(ALM.was.camels).length,Object.keys(ALM.was.races).length,Object.keys(ALM.was.health_reports).length].join()")=='5,6,6')
    t('تحذير البيانات التجريبية يطلع للمالك','مطايا تجريبية' in A.inner_text('#main'))
    # جهاز محدّث يكتب حقل يديد، والقديم يعدل نفس المطية، وبعدها يتحدث
    A.evaluate("AMX=1"); A.locator('#nav [data-a="tab:camels"]').click(); A.locator('[data-a="camel:c1"]').click(); A.locator('[data-a="sheet:camel:c1"]').first.click(); A.fill('#f-tag','77'); A.click('#dlg form button:not([type=button])'); A.wait_for_timeout(300); done(A)
    B.locator('#nav [data-a="tab:camels"]').click(); B.locator('[data-a="camel:c1"]').click(); B.locator('[data-a="sheet:camel:c1"]').click(); B.fill('#f-breed','سلالة ثانية'); B.click('#dlg form button:not([type=button])'); B.wait_for_timeout(300); done(B)
    B.reload(); B.wait_for_timeout(1500); B.reload(); done(B); A.evaluate('ALM.sync(true).then(()=>1)'); done(A)
    t('الجهاز القديم ما يمسح الحقل اليديد',all(x.evaluate("ALM.was.camels.c1.tag+ALM.was.camels.c1.breed")=='77سلالة ثانية' for x in(A,B)),B.evaluate("JSON.stringify(ALM.was.camels.c1)"))
    # حذف البيانات التجريبية
    A.locator('#nav [data-a="tab:camels"]').click(); A.locator('[data-a="sheet:camel"]').click(); A.fill('#f-name','مطيتي'); A.click('#dlg form button:not([type=button])'); A.wait_for_timeout(300); done(A); A.locator('#nav [data-a="tab:home"]').click(); A.click('[data-a="sheet:purge"]'); t('يعرض شو بينحذف قبل الحذف','مياسة' in A.inner_text('#dlg') and 'مطيتي' not in A.inner_text('#dlg')); A.click('#dlg [data-a="purge"]'); A.wait_for_timeout(300); done(A)
    t('حذف التجريبية يخلي مطاياك',A.evaluate("Object.values(ALM.was.camels).map(c=>c.name).join()")=='مطيتي' and A.evaluate("['races','health_reports','workers','tasks','treatments'].map(t=>Object.keys(ALM.was[t]).length).join()")=='0,0,0,0,0',A.evaluate("ALM_MODEL.NAMES.map(t=>t+Object.keys(ALM.was[t]).length).join()"))
    t('ما في أخطاء',not errs,errs[:4])
finally: srv.terminate()
print(f'\nنجح {ok[0]}، فشل {ok[1]}'); sys.exit(1 if ok[1] else 0)
