"""كل دور × كل جدول × مشاهدة وإضافة وتعديل وحذف، ومعاهم غريب من عزبة ثانية، مقارنة بالمتوقع المكتوب هني. الاستعمال: role_matrix.py <قاعدة اختبار> [ملف.json]"""
import subprocess,sys,uuid,json,re
DB=sys.argv[1]; assert DB.startswith('t_') or DB.startswith('almudammer_')
def q(s):
    r=subprocess.run(['psql','-d',DB,'-qAt','-v','ON_ERROR_STOP=1'],input=s,capture_output=True,text=True)
    if r.returncode: raise SystemExit(r.stderr[:800])
    return r.stdout.strip()
# الجدول: (سطر الإضافة بدون farm_id، عمود التعديل، المتوقع لكل دور: m العائلة t المضمّر w العامل v البيطري). R مشاهدة C إضافة U تعديل D حذف
ALL='RCUD'
T={
'camels':("id,name","'@','x'","coat='y'",dict(o=ALL,m='RCU',t='R',w='R',v='R')),
'photos':("id,data","'@','data:image/png;base64,AAAA'","",dict(o='RCD',m='RCD',t='RC',w='R',v='RC')),
'camel_weights':("id,camel_id,weighed_on,kg","'@','k1','2027-01-01',400","kg=401",dict(o=ALL,m=ALL,t=ALL,w='R',v=ALL)),
'camel_measures':("id,camel_id,measured_on,height_cm","'@','k1','2027-01-01',190","height_cm=191",dict(o=ALL,m=ALL,t=ALL,w='R',v=ALL)),
'camel_notes':("id,camel_id,noted_on,body","'@','k1','2027-01-01','x'","body='y'",dict(o=ALL,m=ALL,t=ALL,w='',v=ALL)),
'races':("id,camel_id,race_date","'@','k1','2027-01-01'","position='1'",dict(o=ALL,m=ALL,t=ALL,w='R',v='R')),
'training_programs':("id,name,start_on","'@','x','2027-01-01'","name='y'",dict(o=ALL,m=ALL,t=ALL,w='R',v='R')),
'training_sessions':("id,camel_id,done_on,type","'@','k1','2027-01-01','x'","type='y'",dict(o=ALL,m=ALL,t=ALL,w='R',v='R')),
'health_reports':("id,camel_id,kind,report_date","'@','k1','full','2027-01-01'","fecal='y'",dict(o=ALL,m='RCU',t='RCU',w='',v=ALL)),
'treatments':("id,camel_id,approved_on,name,dose,times,days","'<h2|h3>','k1','2027-01-01','x','x',1,1","dose='y'",dict(o='R',m='R',t='R',w='R',v=ALL)),
'treatment_logs':("id,treatment_id,log_date","'@','h1','2027-01-01'","at_time='05:00'",dict(o=ALL,m=ALL,t=ALL,w=ALL,v='R')),
'treatment_assignments':("id,worker_id","'@','w1'","worker_id=''",dict(o=ALL,m=ALL,t=ALL,w='R',v='R')),
'medical_records':("id,camel_id,kind,on_date,title","'@','k1','injury','2027-01-01','x'","body='y'",dict(o=ALL,m=ALL,t=ALL,w='',v=ALL)),
'medical_records (تشخيص)':("id,camel_id,kind,on_date,title","'@','k1','diagnosis','2027-01-01','x'","body='y'",dict(o='R',m='R',t='R',w='',v=ALL)),
'medical_records (عملية)':("id,camel_id,kind,on_date,title","'@','k1','surgery','2027-01-01','x'","body='y'",dict(o='R',m='R',t='R',w='',v=ALL)),
'medical_records (قرار السباق)':("id,camel_id,kind,on_date,title,status","'@','k1','clearance','2027-01-01','x','unfit'","status='fit'",dict(o='R',m='R',t='R',w='',v=ALL)),
'medications':("id,camel_id,name,dose,times,days,start_on","'@','k1','x','x',1,3,'2027-01-01'","dose='y'",dict(o='R',m='R',t='R',w='R',v=ALL)),
'medication_logs':("id,medication_id,log_date","'@','m1','2027-01-01'","at_time='05:00'",dict(o=ALL,m=ALL,t=ALL,w=ALL,v='R')),
'workers':("id,name","'@','x'","name='y'",dict(o=ALL,m=ALL,t=ALL,w='R',v='R')),
'worker_files':("id,job","'<w2|w3>','x'","job='y'",dict(o=ALL,m=ALL,t='',w='',v='')),
'worker_pay':("id,salary","'<w2|w3>',5","salary=6",dict(o=ALL,m=ALL,t='',w='',v='')),
'attendance':("id,worker_id,on_date,status","'w1|2027-01-0<2|3>','w1','2027-01-0<2|3>','present'","note='y'",dict(o=ALL,m=ALL,t='',w='',v='')),
'tasks':("id,type,task_date","'@','x','2027-01-01'","note='y'",dict(o=ALL,m=ALL,t=ALL,w='R',v='R')),
'task_logs':("id,kind,ref,log_date,item","'@','task','x','2027-01-01','c'","at_time='05:00'",dict(o=ALL,m=ALL,t=ALL,w=ALL,v='R')),
'week_schedules':("id","'@'","worker_id='w1'",dict(o=ALL,m=ALL,t=ALL,w='R',v='R')),
'feeding_plans':("id","'@'","meals='{\"am\":{}}'",dict(o=ALL,m=ALL,t=ALL,w='R',v='R')),
'feeding_logs':("id,camel_id,log_date","'@','k1','2027-01-01'","am='all'",dict(o=ALL,m=ALL,t=ALL,w=ALL,v='R')),
'farm_settings':("id,value","'mt','{}'","value='[1]'",dict(o=ALL,m=ALL,t=ALL,w='R',v='R')),
'inventory_items':("id,name","'@','x'","note='y'",dict(o=ALL,m=ALL,t='R',w='',v='')),
'inventory_moves':("id,item_id,moved_on,kind,qty","'@','i1','2027-01-01','in',1","note='y'",dict(o=ALL,m=ALL,t='R',w='',v='')),
'expenses':("id,spent_on,amount","'@','2027-01-01',5","note='y'",dict(o=ALL,m=ALL,t='',w='',v='')),
'expenses (راتب)':("id,spent_on,amount,worker_id","'@','2027-01-01',5,'w1'","note='y'",dict(o=ALL,m=ALL,t='',w='',v='')),
'farm_members':("user_id,role_id","gen_random_uuid(),'vet'","role_id='vet'",dict(o='R',m='R',t='R',w='R',v='R')),
'farm_invitations':("role_id,code_hash,expires_at,created_by","'vet','x',now(),gen_random_uuid()","label='y'",dict(o='R',m='',t='',w='',v='')),
'farm_role_overrides':("id,role_id,permission_id,allowed","'vet|finance.read','vet','finance.read',true","allowed=true",dict(o='R',m='R',t='R',w='R',v='R')),
'subscriptions':("plan","'pro'","plan='pro'",dict(o='R',m='',t='',w='',v='')),
'audit_logs':("action,table_name,row_id","'insert','x','x'","actor_name='y'",dict(o='R',m='R',t='',w='',v='')),
}
U={k:str(uuid.uuid4()) for k in 'omtwvs'}; J=lambda u:f"select set_config('request.jwt.claims','{{\"sub\":\"{u}\",\"role\":\"authenticated\"}}',true);"
q("insert into auth.users(id,email) values "+','.join(f"('{u}','{u}@test.invalid')" for u in U.values()))
F=q("begin;"+J(U['o'])+"set local role authenticated; select public.create_farm('مصفوفة'); commit;").split()[-1]; q("begin;"+J(U['s'])+"set local role authenticated; select public.create_farm('غريبة'); commit;")
q(''.join(f"insert into public.farm_members(farm_id,user_id,role_id) values ('{F}','{U[k]}','{r}');" for k,r in(('m','manager'),('t','trainer'),('w','worker'),('v','vet'))))
q(f"""insert into public.camels(farm_id,id,name) values ('{F}','k1','x'); insert into public.workers(farm_id,id,name) values ('{F}','w1','x'),('{F}','w2','y'),('{F}','w3','z'); insert into public.health_reports(farm_id,id,camel_id,kind,report_date) values ('{F}','h1','k1','full','2027-01-01'),('{F}','h2','k1','full','2027-01-01'),('{F}','h3','k1','full','2027-01-01');
insert into public.treatments(farm_id,id,camel_id,approved_on,name,dose,times,days) values ('{F}','h1','k1','2027-01-01','x','x',1,1); insert into public.medications(farm_id,id,camel_id,name,dose,times,days,start_on) values ('{F}','m1','k1','x','x',1,3,'2027-01-01'); insert into public.inventory_items(farm_id,id,name) values ('{F}','i1','x'); insert into public.farm_role_overrides values ('{F}','worker|health.read','worker','health.read',false); insert into public.farm_invitations(farm_id,role_id,code_hash,expires_at,created_by) values ('{F}','vet','seed{F}',now(),'{U['o']}')""")
SQL="create temp table o(t text,w text,x text); grant all on o to public; create function pg_temp.n(s text) returns bigint language plpgsql as $$ declare c bigint; begin execute s; get diagnostics c=row_count; raise exception using errcode='P0099', message=c::text; exception when sqlstate 'P0099' then return sqlerrm::bigint; when others then return -1; end $$;\n"
for t,(c,v,up,_) in T.items():
    tb=t.split()[0]; has=('id' in c.split(',')); sid=lambda s:re.sub(r'<([^|>]*)\|([^>]*)>',r'\1' if s=='seed' else r'\2',v.replace('@',s)).replace('\\"','"'); seed=f"insert into public.{tb}(farm_id,{c}) values ('{F}',{sid('seed')}) on conflict do nothing;" if tb not in('farm_members','farm_invitations','farm_role_overrides','subscriptions','audit_logs','farm_settings') else (f"insert into public.farm_settings(farm_id,id,value) values ('{F}','foods','[]') on conflict do nothing;" if tb=='farm_settings' else '')
    first=sid('seed').split(',')[0]; wh=f"farm_id='{F}'"+(f" and id={first}" if seed and tb!='farm_settings' else " and id='foods'" if tb=='farm_settings' else '')
    for k,u in U.items():
        SQL+="begin; savepoint a;"+J(U['v'] )+seed+J(u)+"set local role authenticated;"
        e=lambda s:"pg_temp.n("+"$q$"+s+"$q$)"
        sel='id' if tb=='farm_invitations' else '1'
        SQL+=f"insert into o select '{t}','{k}',concat(case when {e(f'select {sel} from public.{tb} where {wh}')}>0 then 'R' end, case when {e(f'insert into public.{tb}(farm_id,{c}) values ({chr(39)}{F}{chr(39)},{sid('new')})')}>0 then 'C' end, {'case when '+e(f'update public.{tb} set '+up+' where '+wh)+chr(62)+chr(48)+' then '+chr(39)+'U'+chr(39)+' end' if up else 'null'}, case when {e(f'delete from public.{tb} where {wh}')}>0 then 'D' end);"
        SQL+="reset role; create temp table if not exists keep(t text,w text,x text); "
        SQL+=f"select 'OUT|'||t||'|'||w||'|'||x from o where t='{t}' and w='{k}'; rollback;\n"
SQL=SQL.replace("create temp table if not exists keep(t text,w text,x text); ","")
got={}
for l in q(SQL).splitlines():
    if l.startswith('OUT|'): _,t,k,x=l.split('|'); got.setdefault(t,{})[k]=x
bad=[]; n=0
for t,(c,v,up,ex) in T.items():
    for k in U:
        n+=1; want=ex.get(k,''); g=got.get(t,{}).get(k)
        if g!=want: bad.append(f'{t} / {k}: المتوقع {want or "-"} والموجود {g or "-"}')
print('\n'.join(bad)); print(f'خانات: {n}، مطابقة: {n-len(bad)}، مخالفة: {len(bad)}، فحوصات عمليات: {n*4}')
if len(sys.argv)>2: json.dump(got,open(sys.argv[2],'w'),ensure_ascii=False)
sys.exit(1 if bad else 0)
