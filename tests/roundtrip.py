"""كل بيانات التطبيق تروح لسطور القاعدة وترجع نفسها، والتطبيق بدون حساب يتم مثل ما هو"""
import json,sys
from playwright.sync_api import sync_playwright
with sync_playwright() as p:
    q=p.chromium.launch().new_context(bypass_csp=True,viewport={'width':390,'height':844}).new_page(); er=[]; q.on('pageerror',lambda e:er.append(str(e))); q.goto('http://localhost:8130/almudammer/')
    r=q.evaluate("""()=>{const M=ALM_MODEL,S=JSON.parse(localStorage['hejin-proto-1']).S,img='data:image/jpeg;base64,'+btoa('x'.repeat(50));
      S.camels[0].photo=img;S.camels[0].pics=[img,img+'AA'];S.races[0].pic=img;S.races[0].start='2026-12-30';S.races[0].per='الصبح';S.assign={p2:'w1'};S.logs=[{r:'p2',w:'w1',d:'2026-12-31',h:'08:00'},{r:'p2',w:'w2',d:'2026-12-31',h:'20:00'}];
      S.camels[1].weight.push([S.camels[1].weight[0][0],480]);S.camels[1].notes=[['2026-12-31','ب'],['2026-12-30','أ']];S.tasks[0].done={[S.tasks[0].date]:{c1:{h:'09:00',w:'w1'}}};S.pdone={['2026-12-31|r1']:{'وزن الماء':{h:'1:00',w:''}}};S.wdone={['2026-12-31|حول']:{c1:{h:'2:00',w:'w2'}}};delete S.plan.k;S.week={'حول':{0:'تفحيم'}};S.weekW={'حول':'w2'};
      const R=M.toRows(S,'f'),W=Object.fromEntries(M.NAMES.map(t=>[t,Object.fromEntries(Object.entries(JSON.parse(JSON.stringify(R[t]))).map(([k,v])=>[k,M.clean(t,v)]))]));
      const B=JSON.parse(localStorage['hejin-proto-1']).S,Z=M.fromRows(W,{blank:{...B,camels:[],races:[]}});
      const norm=o=>{const x=JSON.parse(JSON.stringify(o));delete x.vets;delete x.links;delete x.chat;for(const k of['clean','mk','pl','f3','logs'])delete x[k];const by=(a,b)=>a.id<b.id?-1:1;for(const k of['camels','races','reports','tasks','workers'])x[k].sort(by);
        for(const r of x.reports){r.fecal??='';r.ok??=''}for(const r of x.races){r.per??='';r.start??='';r.km=+r.km}delete x.plan.min;delete x.plan.k;for(const k in x.fl)if(!Object.keys(x.fl[k]).length)delete x.fl[k];
        for(const d of['wdone','pdone'])for(const k in x[d])if(!Object.keys(x[d][k]).length)delete x[d][k];return x};
      const a=norm(S),b=norm(Z),bad=[];for(const k of new Set([...Object.keys(a),...Object.keys(b)]))if(!M.same(a[k],b[k]))bad.push([k,JSON.stringify(a[k]).slice(0,300),JSON.stringify(b[k]).slice(0,300)]);
      return {bad,again:M.diff(W,Object.fromEntries(M.NAMES.map(t=>[t,Object.fromEntries(Object.entries(M.toRows(Z,'f')[t]).map(([k,v])=>[k,M.clean(t,v)]))]))).length,n:M.NAMES.map(t=>Object.keys(R[t]).length)}}""")
    print(json.dumps(r,ensure_ascii=False)); print(er); sys.exit(1 if r['bad'] or r['again'] or er else 0)
