"""يبني index.html وsw.js من src/app.html وملفات js. التشغيل: python3 tools/build.py"""
import hashlib,json,os,datetime
OUT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)));SRC=f'{OUT}/src/app.html'
JS=['vendor/supabase.js','config.js','js/model.js','js/sync.js','js/ui.js','js/export.js','js/modules.js','js/chat.js']
s=open(SRC,encoding='utf-8').read()
def r(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a[:80]); s=s.replace(a,b)
r('<title>نموذج تطبيق الهجن</title>','<title>المضمّر</title>')
a=s.index('<meta name="claude:search"');b=s.index('>',a)+2;s=s[:a]+s[b:]
r('content="width=device-width,initial-scale=1"','content="width=device-width,initial-scale=1,viewport-fit=cover"')
a=s.index('<link href="https://fonts.googleapis.com');b=s.index('>',a)+1
faces=''.join(f"@font-face{{font-family:'{n}';font-weight:{w};font-display:swap;src:url(fonts/{f}-{k}-{w}-normal.woff2) format('woff2');unicode-range:{u}}}" for n,f,ws in (('Alexandria','alexandria',(500,700)),('IBM Plex Sans Arabic','ibm-plex-sans-arabic',(400,600))) for w in ws for k,u in (('arabic','U+0600-06FF,U+0750-077F,U+0870-088E,U+0890-0891,U+0897-08E1,U+08E3-08FF,U+200C-200E,U+2010-2011,U+204F,U+2E41,U+FB50-FDFF,U+FE70-FE74,U+FE76-FEFC'),('latin','U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+2000-200B,U+2012-206F,U+20AC,U+2122,U+2212,U+2215')))
s=s[:a]+'''<meta http-equiv="Content-Security-Policy" content="default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; media-src 'self' data: blob:; connect-src 'self' https://*.supabase.co; base-uri 'none'; form-action 'self'; object-src 'none'">
<meta name="theme-color" content="#3a2618">
<meta name="description" content="تطبيق ملاك الهجن: ملف لكل مطية، والسباقات، وخطة المفحام، ومهام العمال.">
<link rel="manifest" href="manifest.webmanifest">
<link rel="icon" href="icons/icon-192.png">
<link rel="apple-touch-icon" href="icons/apple-touch-icon.png">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-title" content="المضمّر">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<style>'''+faces+'''</style>'''+s[b:]
r('.code{font:700 26px','''.demo{padding-top:calc(8px + env(safe-area-inset-top))}nav{padding-bottom:calc(4px + env(safe-area-inset-bottom))}dialog{padding-bottom:calc(24px + env(safe-area-inset-bottom))}.toast{bottom:calc(84px + env(safe-area-inset-bottom))}
#bar{background:var(--card);padding:10px 16px;font-size:14px;border-bottom:1px solid var(--line)}#bar[hidden]{display:none}
.code{font:700 26px''')
r('</style>\n<div class="demo">',open(f'{OUT}/src/modules.css',encoding='utf-8').read()+'</style>\n<div class="demo">')
r('<p>نموذج تجريبي، كل البيانات أمثلة. شوف التطبيق بعين:</p>','<div class="row sp" style="margin-bottom:8px"><p id="mode" style="margin:0">نسخة تجريبية، بياناتك محفوظة في هالتلفون بس. شوف التطبيق بعين:</p><button type="button" id="acc" data-a="sheet:account" hidden style="flex:none;min-height:44px;padding:6px 14px">حسابي</button></div>')
r('<main id="main"></main>','<div id="bar" class="row sp" hidden></div>\n<main id="main"></main>')
r("localStorage.setItem(KEY,JSON.stringify({S,V}))}catch(e){}","localStorage.setItem(KEY,JSON.stringify({S,V}));full=0}catch(e){if(!full){full=1;setTimeout(()=>say('الذاكرة امتلت وآخر تعديل ما انحفظ. احذف صور أو سوّ نسخة احتياطية.'),0)}}")
r("const save=()=>{","let full=0;const save=()=>{if(AM.cloud)return AM.cloud.changed();")
r("${btn('sheet:reset','رجّع البيانات التجريبية','no')}</div>`","${btn('sheet:reset','رجّع البيانات التجريبية','no')}</div><h2 style=\"margin-top:24px\">النسخة الاحتياطية</h2><div class=\"card stack\"><p>إذا انحذف التطبيق أو تغير التلفون، بياناتك ترجع من هالملف.</p><div class=\"row\" style=\"flex-wrap:wrap\">${btn('backup','احفظ نسخة')}${btn('restore','رجّع نسخة','q')}</div></div><p class=\"mut\" style=\"margin-top:14px;text-align:center\">إصدار <bdi>${VER}</bdi></p>`")
r(" reset(){S=seed()",""" async backup(){const f=new File([JSON.stringify({app:'almudammer',v:1,S})],`almudammer-${day(0)}.json`,{type:'application/json'});if(navigator.canShare?.({files:[f]})&&matchMedia('(pointer:coarse)').matches){try{await navigator.share({files:[f]});return}catch(e){if(e.name==='AbortError')return}}const a=document.createElement('a');a.href=URL.createObjectURL(f);a.download=f.name;a.click();setTimeout(()=>URL.revokeObjectURL(a.href),9e3);say('انحفظت النسخة')},
 restore(){const i=document.createElement('input');i.type='file';i.accept='.json,application/json';i.onchange=async()=>{try{const o=JSON.parse(await i.files[0].text());if(o.app!=='almudammer'||!Array.isArray(o.S?.camels))throw 0;BK=o.S;open('restore')}catch(e){say('هالملف مب نسخة من التطبيق')}};i.click()},
 dorestore(){S=upgrade(BK);V=V0();if(!S.vets.some(v=>v.id===V.vet))V.vet=S.vets[0]?.id;close();render(1);say('رجعت بياناتك')},
 update(){location.reload()},hidebar(){try{localStorage.setItem('almudammer-tip','1')}catch(e){}$('bar').hidden=true},async install(){$('bar').hidden=true;await IP?.prompt?.()},
 reset(){S=seed()""")
r(" reset:()=>`<div class"," restore:()=>`<div class=\"stack\"><h2>ترجّع هالنسخة؟</h2><p>فيها ${BK.camels.length} مطية. بتنحط مكان كل البيانات اللي في التطبيق الحين.</p><div class=\"row\">${btn('dorestore','رجّعها')}${btn('close','إلغاء','q')}</div></div>`,\n reset:()=>`<div class")
i=s.index('<script>');s=s[:i]+''.join(f'<script src="{f}?v=@VER@"></script>\n' for f in JS)+s[i:]
VER_AT=s.index("const $=i=>document.getElementById(i)")
ver=datetime.date.today().strftime('%Y.%m.%d')+'-'+hashlib.sha256((s+''.join(open(f'{OUT}/{f}',encoding='utf-8').read() for f in JS)+open(__file__,encoding='utf-8').read()).encode()).hexdigest()[:5]
s=s[:VER_AT]+f"const VER='{ver}';let BK=null,IP=null;\n"+s[VER_AT:]
r("h?.ready?h.ready(start):start(h?.data??{});","""/* الجسر بين التطبيق وملفات الحساب والمزامنة */
const AM={get S(){return S},set S(x){S=x},get V(){return V},set V(x){V=x},arg:()=>D?.a,cloud:null,V0,render,open,close,say,sheets,acts,forms,views,ROLES,btn,inp,wrap,opt,esc,fmt,EM,get D(){return D},up:x=>upgrade(x),H:{C,tys,AMT,PMT,pad,iso,day,dt,left,inD,addD,wday,uid,pic,item,stTag,chipsRow,raceLine,reps,past,next,active,state,medsOn,given,progress,tasksOn,tFull,tDone,tCam,bad,KINDS,PANEL,GROUPS,fulls,verdict,prevOf,summ,agesIn,AGES,DAYS,camelSvg,curW,file,done,dietOf,dietTxt,fl,sess,TABS,IC,feedView,vetOf,wName,MED,mine},
 blank:()=>upgrade({clean:1,mk:1,pl:1,f3:1,farm:{name:'',place:'',em:'أبوظبي'},vets:[],links:[],camels:[],races:[],reports:[],logs:[],chat:{},foods:[...FOODS,'اللقم','التمر'],diet:{'لقايا':DIET()}})};
const UI=window.ALM_UI;window.ALM_MOD?.attach(AM);window.ALM_CHAT?.attach(AM);UI?.attach(AM);
(async()=>{if(UI?.active()){$('main').innerHTML='<p class="card" style="margin-top:20px">يفتح العزبة...</p>';let o=null;try{o=JSON.parse(localStorage.getItem(KEY))?.S}catch(e){}if(await UI.boot(o?upgrade(o):AM.blank()))return}start({});UI?.idle()})();
/* التثبيت والتحديث */
const alone=()=>matchMedia('(display-mode:standalone)').matches||navigator.standalone===true;
const bar=t=>{$('bar').innerHTML=t;$('bar').hidden=false};let tip=0;try{tip=localStorage.getItem('almudammer-tip')}catch(e){}
if(alone())navigator.storage?.persist?.();
else if(!tip&&/iPhone|iPad|iPod/.test(navigator.userAgent)||!tip&&navigator.platform==='MacIntel'&&navigator.maxTouchPoints>1)bar(`<span>عشان تثبته: افتحه في Safari، اضغط زر المشاركة، وبعدها "إضافة إلى الشاشة الرئيسية".</span>${btn('hidebar','تم','q')}`);
addEventListener('beforeinstallprompt',e=>{e.preventDefault();IP=e;if(!alone())bar(`<span>ثبّت التطبيق في تلفونك.</span>${btn('install','ثبّت')}`)});
const check=async()=>{try{const v=await(await fetch('version.json?'+Date.now(),{cache:'no-store'})).json();if(v.v!==VER)bar(`<span><b>نزل تحديث جديد.</b> بياناتك تتم مثل ما هي.</span>${btn('update','حدّث')}`)}catch(e){}};
if('serviceWorker'in navigator&&location.protocol.startsWith('http')){navigator.serviceWorker.register('sw.js',{updateViaCache:'none'}).catch(()=>{});check();document.addEventListener('visibilitychange',()=>{if(!document.hidden)check()})}""")
s=s.replace('?v=@VER@',f'?v={ver}')
w=lambda n,t:open(f'{OUT}/{n}','w',encoding='utf-8').write(t)
w('index.html',s);w('.nojekyll','');w('version.json',json.dumps({'v':ver}))
w('manifest.webmanifest',json.dumps({'id':'./','name':'المضمّر: عزبة الهجن','short_name':'المضمّر','description':'تطبيق ملاك الهجن','lang':'ar','dir':'rtl','start_url':'./','scope':'./','display':'standalone','orientation':'portrait','background_color':'#e6d3b1','theme_color':'#3a2618','icons':[{'src':'icons/icon-192.png','sizes':'192x192','type':'image/png'},{'src':'icons/icon-512.png','sizes':'512x512','type':'image/png'},{'src':'icons/maskable-512.png','sizes':'512x512','type':'image/png','purpose':'maskable'}]},ensure_ascii=False,indent=1))
files=['./','manifest.webmanifest']+[f'{x}?v={ver}' for x in JS]+[f'icons/{x}' for x in sorted(os.listdir(f'{OUT}/icons'))]+[f'fonts/{x}' for x in sorted(os.listdir(f'{OUT}/fonts')) if x.endswith('woff2')]
w('sw.js',f"""const C='almudammer-{ver}',F={json.dumps(files)};
self.addEventListener('install',e=>e.waitUntil(caches.open(C).then(c=>c.addAll(F.map(u=>new Request(u,{{cache:'reload'}})))).then(()=>self.skipWaiting())));
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x.startsWith('almudammer-')&&x!==C).map(x=>caches.delete(x)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',e=>{{const u=new URL(e.request.url);if(e.request.method!=='GET'||u.origin!==location.origin||u.pathname.endsWith('version.json'))return;
 if(e.request.mode==='navigate'){{e.respondWith((async()=>{{const t=new AbortController(),i=setTimeout(()=>t.abort(),4000);try{{const r=await fetch('./',{{cache:'no-store',signal:t.signal}});clearTimeout(i);if(!r.ok)throw 0;const c=await caches.open(C);await c.put('./',r.clone());return r}}catch(x){{return (await caches.match('./'))||Response.error()}}}})());return}}
 e.respondWith(caches.match(e.request).then(r=>r||fetch(e.request)))}});
""")
print(ver)
