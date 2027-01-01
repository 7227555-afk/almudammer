"""تزامن المخزون: عدة أجهزة تصرف من نفس الصنف في نفس اللحظة. الاستعمال: stock_concurrency.py <قاعدة اختبار>. لا يشتغل على الإنتاج."""
import subprocess,sys,threading,uuid
DB=sys.argv[1]; assert DB.startswith('t_') or DB.startswith('almudammer_'),'قاعدة اختبار بس'
def q(s,ok=True):
    r=subprocess.run(['psql','-d',DB,'-qAt','-v','ON_ERROR_STOP=1','-c',s],capture_output=True,text=True)
    if ok and r.returncode: raise SystemExit(r.stderr)
    return r
ok=[0,0]
def t(n,c,g=''): ok[0 if c else 1]+=1; print(('نجح  ' if c else 'فشل  ')+n+('' if c else f'  <-- {g}'))
u,f=str(uuid.uuid4()),''
q(f"insert into auth.users(id,email) values ('{u}','{u}@test.invalid')"); J=f"select set_config('request.jwt.claims','{{\"sub\":\"{u}\",\"role\":\"authenticated\"}}',false); set role authenticated;"
f=q(J+"select public.create_farm('تزامن')").stdout.split()[-1]
def item(i,n): q(f"insert into public.inventory_items(farm_id,id,name,quantity) values ('{f}','{i}','{i}',{n})")
def race(sqls):
    R=[None]*len(sqls); B=threading.Barrier(len(sqls))
    def go(k): B.wait(); R[k]=q(J+sqls[k],False)
    T=[threading.Thread(target=go,args=(k,)) for k in range(len(sqls))]; [x.start() for x in T]; [x.join() for x in T]; return R
bal=lambda i:float(q(f"select quantity+coalesce((select sum(case kind when 'in' then qty else -qty end) from public.inventory_moves m where m.farm_id=i.farm_id and m.item_id=i.id),0) from public.inventory_items i where farm_id='{f}' and id='{i}'").stdout)
out=lambda k,i,n,w=0.15:f"begin; insert into public.inventory_moves(farm_id,id,item_id,moved_on,kind,qty) values ('{f}','{k}','{i}',current_date,'out',{n}); select pg_sleep({w}); commit;"
item('a',10); R=race([out('a1','a',7,.5),out('a2','a',7,.5)]); n=sum(r.returncode==0 for r in R); t('جهازين يصرفون 7 من 10: واحد بس ينجح',n==1 and bal('a')==3,(n,bal('a')))
item('b',20); R=race([out(f'b{k}','b',1,.02) for k in range(40)]); n=sum(r.returncode==0 for r in R); t('40 جهاز يصرفون 1 من 20: ينجح 20 بالضبط',n==20 and bal('b')==0,(n,bal('b')))
item('c',0); q(f"insert into public.inventory_moves(farm_id,id,item_id,moved_on,kind,qty) values ('{f}','c0','c',current_date,'in',5)")
R=race([out('c1','c',5,.4),f"begin; delete from public.inventory_moves where farm_id='{f}' and id='c0'; select pg_sleep(.4); commit;"]); t('صرف وحذف الدخول في نفس الوقت: الرصيد ما يصير سالب',bal('c')>=0 and sum(r.returncode==0 for r in R)==1,(bal('c'),[r.stderr[:120] for r in R]))
item('d',10); R=race([out('d1','d',8,.4),f"begin; update public.inventory_items set quantity=2 where farm_id='{f}' and id='d'; select pg_sleep(.4); commit;"]); t('صرف وتعديل الافتتاحي في نفس الوقت: ما يصير سالب',bal('d')>=0 and sum(r.returncode==0 for r in R)==1,(bal('d'),[r.stderr[:120] for r in R]))
item('e',5); item('g',5); m=lambda k,x,y:f"begin; insert into public.inventory_moves(farm_id,id,item_id,moved_on,kind,qty) values ('{f}','{k}x','{x}',current_date,'out',1),('{f}','{k}y','{y}',current_date,'out',1); select pg_sleep(.1); commit;"
R=race([m(f'm{k}','e','g') if k%2 else m(f'm{k}','g','e') for k in range(6)]); dead=sum('deadlock' in r.stderr for r in R); t('صنفين بترتيب معكوس: الرصيد سليم',bal('e')>=0 and bal('e')==bal('g')==5-sum(r.returncode==0 for r in R),(bal('e'),bal('g'),dead)); print(f'      (تعارض أقفال انحل بالرفض وإعادة المحاولة: {dead})')
R=[q(J+out('same','b',1),False),q(J+f"insert into public.inventory_moves(farm_id,id,item_id,moved_on,kind,qty) values ('{f}','dup','a',current_date,'out',1)",False),q(J+f"insert into public.inventory_moves(farm_id,id,item_id,moved_on,kind,qty) values ('{f}','dup','a',current_date,'out',1)",False)]
t('إعادة إرسال نفس الحركة ما تنحسب مرتين',R[1].returncode==0 and R[2].returncode!=0 and bal('a')==2,bal('a'))
print(f'\nنجح {ok[0]}، فشل {ok[1]}'); sys.exit(1 if ok[1] else 0)
