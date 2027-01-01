-- اختبار صلاحيات الأقسام. يتراجع عن كل شي في الأخير.
begin;
create temp table r(n int generated always as identity, test text, ok boolean, got text) on commit drop;
grant all on r to public;
create function pg_temp.t(who uuid, test text, want text, q text) returns void language plpgsql as $$
declare c bigint := -1; e text := '';
begin
  perform set_config('request.jwt.claims', json_build_object('sub', who, 'role', 'authenticated')::text, true);
  begin
    set local role authenticated; execute q; get diagnostics c = row_count;
  exception when others then e := sqlerrm; c := -1; end;
  reset role;
  insert into r(test, ok, got) values (test, case when want = 'ok' then c > 0 when want = 'no' then c < 1 when want like '!%' then e = substr(want, 2) else c = want::bigint end, case when e <> '' then e else c::text end);
end $$;
do $$
declare own uuid := gen_random_uuid(); dad uuid := gen_random_uuid(); wrk uuid := gen_random_uuid(); vet uuid := gen_random_uuid(); trn uuid := gen_random_uuid(); str uuid := gen_random_uuid();
  f uuid; g uuid; cd text[]; n bigint; t text;
begin
  insert into auth.users(id, email, raw_user_meta_data) select u.i, u.e||'-'||u.i||'@test.invalid', jsonb_build_object('full_name', u.e) from (values (own,'own'),(dad,'dad'),(wrk,'wrk'),(vet,'vet'),(trn,'trn'),(str,'str')) u(i,e);
  perform set_config('request.jwt.claims', json_build_object('sub', own)::text, true); set local role authenticated;
  f := public.create_farm('عزبة الأقسام');
  foreach t in array array['manager','worker','vet','trainer'] loop cd := cd || (select i.code from public.create_invitation(f, t, '') i); end loop;
  insert into public.camels(farm_id,id,name,tag,owner_name) values (f,'k1','ريم','7','سالم');
  insert into public.workers(farm_id,id,name) values (f,'w1','أنور');
  reset role;
  perform pg_temp.t(dad,'العائلة تنضم','ok',format('select public.accept_invitation(%L)',cd[1])); perform pg_temp.t(wrk,'العامل ينضم','ok',format('select public.accept_invitation(%L)',cd[2]));
  perform pg_temp.t(vet,'البيطري ينضم','ok',format('select public.accept_invitation(%L)',cd[3])); perform pg_temp.t(trn,'المضمّر ينضم بدوره','ok',format('select public.accept_invitation(%L)',cd[4]));
  perform pg_temp.t(str,'الغريب يسوي عزبته','ok',$q$select public.create_farm('عزبة ثانية')$q$); select id into g from public.farms where owner_id = str;
  insert into public.camels(farm_id,id,name) values (g,'z1','غريبة');

  -- التدريب
  perform pg_temp.t(trn,'المضمّر يسوي برنامج','ok',format($q$insert into public.training_programs(farm_id,id,name,camel_ids,start_on) values (%L,'p1','برنامج','["k1"]','2027-01-01')$q$,f));
  perform pg_temp.t(trn,'المضمّر يسجل تمرين','ok',format($q$insert into public.training_sessions(farm_id,id,camel_id,done_on,type,km,seconds,effort) values (%L,'s1','k1','2027-01-01','مفحام',6,540,4)$q$,f));
  perform pg_temp.t(wrk,'العامل ما يسجل تمرين','no',format($q$insert into public.training_sessions(farm_id,id,camel_id,done_on,type) values (%L,'s2','k1','2027-01-01','مفحام')$q$,f));
  perform pg_temp.t(own,'تمرين بمسافة غلط ينرفض','no',format($q$insert into public.training_sessions(farm_id,id,camel_id,done_on,type,km) values (%L,'s3','k1','2027-01-01','x',-5)$q$,f));
  perform pg_temp.t(str,'الغريب ما يربط تمرين بمطية عزبة ثانية','no',format($q$insert into public.training_sessions(farm_id,id,camel_id,done_on,type) values (%L,'s4','k1','2027-01-01','x')$q$,g));
  perform pg_temp.t(trn,'المضمّر يضيف نتيجة سباق','ok',format($q$insert into public.races(farm_id,id,camel_id,race_date,season,trainer,prize) values (%L,'r1','k1','2027-01-02','2026/2027','راشد',5000)$q$,f));
  perform pg_temp.t(trn,'المضمّر ما يضيف مطية','no',format($q$insert into public.camels(farm_id,id,name) values (%L,'k9','x')$q$,f));
  perform pg_temp.t(trn,'المضمّر ما يشوف الحسابات','0','select 1 from public.expenses');

  -- الطب
  foreach t in array array['diagnosis','surgery','clearance'] loop
    perform pg_temp.t(own,'المالك ما يضيف '||t,'!vet_only',format($q$insert into public.medical_records(farm_id,id,camel_id,kind,on_date,title,status) values (%L,'m0','k1',%L,'2027-01-01','x',%L)$q$,f,t,case when t='clearance' then 'fit' else 'open' end));
  end loop;
  perform pg_temp.t(vet,'البيطري يضيف تشخيص','ok',format($q$insert into public.medical_records(farm_id,id,camel_id,kind,on_date,title) values (%L,'m1','k1','diagnosis','2027-01-01','تشخيص')$q$,f));
  perform pg_temp.t(vet,'قرار السباق بحالة غلط ينرفض','!bad_status',format($q$insert into public.medical_records(farm_id,id,camel_id,kind,on_date,title,status) values (%L,'m2','k1','clearance','2027-01-01','x','open')$q$,f));
  perform pg_temp.t(vet,'البيطري يقرر أهلية السباق','ok',format($q$insert into public.medical_records(farm_id,id,camel_id,kind,on_date,title,status) values (%L,'m3','k1','clearance','2027-01-01','مؤهلة','fit')$q$,f));
  perform pg_temp.t(dad,'العائلة تسجل إصابة','ok',format($q$insert into public.medical_records(farm_id,id,camel_id,kind,on_date,title) values (%L,'m4','k1','injury','2027-01-01','جرح')$q$,f));
  perform pg_temp.t(dad,'العائلة ما تحول الإصابة لتشخيص','!vet_only',$q$update public.medical_records set kind='diagnosis' where id='m4'$q$);
  perform pg_temp.t(dad,'العائلة ما تعدل التشخيص','!vet_only',$q$update public.medical_records set title='x' where id='m1'$q$);
  perform pg_temp.t(dad,'العائلة ما تحذف التشخيص','no',$q$delete from public.medical_records where id='m1'$q$);
  perform pg_temp.t(own,'المالك ما يكتب دواء','no',format($q$insert into public.medications(farm_id,id,camel_id,name,dose,times,days,start_on) values (%L,'d0','k1','x','x',1,1,'2027-01-01')$q$,f));
  perform pg_temp.t(vet,'فترة سحب بدون مصدر تنرفض','no',format($q$insert into public.medications(farm_id,id,camel_id,name,dose,times,days,start_on,withdraw_until) values (%L,'d0','k1','x','x',1,1,'2027-01-01','2027-02-01')$q$,f));
  perform pg_temp.t(vet,'البيطري يكتب دواء بفترة سحب ومصدر','ok',format($q$insert into public.medications(farm_id,id,camel_id,name,dose,times,days,start_on,withdraw_until,withdraw_source) values (%L,'d1','k1','x','x',1,1,'2027-01-01','2027-02-01','نشرة')$q$,f));
  perform pg_temp.t(own,'المالك ما يغير الجرعة ولا فترة السحب','no',$q$update public.medications set dose='y', withdraw_until=null where id='d1'$q$);
  perform pg_temp.t(wrk,'العامل يشوف الدواء','1','select 1 from public.medications');
  perform pg_temp.t(wrk,'العامل يسجل إعطاء الدواء','ok',format($q$insert into public.medication_logs(farm_id,id,medication_id,log_date) values (%L,'l1','d1','2027-01-01')$q$,f));
  perform pg_temp.t(wrk,'العامل ما يشوف السجل الطبي','0','select 1 from public.medical_records');
  perform pg_temp.t(trn,'المضمّر يشوف السجل الطبي','3','select 1 from public.medical_records');

  -- العمال والرواتب
  perform pg_temp.t(dad,'العائلة تكتب ملف العامل','ok',format($q$insert into public.worker_files(farm_id,id,salary) values (%L,'w1',1500)$q$,f));
  perform pg_temp.t(dad,'العائلة تسجل الحضور','ok',format($q$insert into public.attendance(farm_id,id,worker_id,on_date,status) values (%L,'w1|2027-01-01','w1','2027-01-01','present')$q$,f));
  perform pg_temp.t(dad,'حضورين لنفس اليوم ينرفض','no',format($q$insert into public.attendance(farm_id,id,worker_id,on_date,status) values (%L,'zz','w1','2027-01-01','absent')$q$,f));
  perform pg_temp.t(wrk,'العامل ما يشوف الرواتب','0','select 1 from public.worker_files');
  perform pg_temp.t(trn,'المضمّر ما يشوف الرواتب','0','select 1 from public.worker_files');
  perform pg_temp.t(vet,'البيطري ما يشوف الحضور','0','select 1 from public.attendance');

  -- المخزون والحسابات
  perform pg_temp.t(dad,'العائلة تضيف صنف','ok',format($q$insert into public.inventory_items(farm_id,id,name,quantity,low_at) values (%L,'i1','شعير',100,20)$q$,f));
  perform pg_temp.t(dad,'العائلة تسجل صرف','ok',format($q$insert into public.inventory_moves(farm_id,id,item_id,moved_on,kind,qty,camel_id) values (%L,'v1','i1','2027-01-01','out',5,'k1')$q$,f));
  perform pg_temp.t(trn,'المضمّر يشوف المخزون','1','select 1 from public.inventory_items');
  perform pg_temp.t(trn,'المضمّر ما يصرف','no',format($q$insert into public.inventory_moves(farm_id,id,item_id,moved_on,kind,qty) values (%L,'v2','i1','2027-01-01','out',5)$q$,f));
  perform pg_temp.t(wrk,'العامل ما يشوف المخزون','0','select 1 from public.inventory_items');
  perform pg_temp.t(dad,'العائلة تسجل إيراد','ok',format($q$insert into public.expenses(farm_id,id,spent_on,amount,kind,category) values (%L,'x1','2027-01-01',5000,'income','جوائز')$q$,f));
  perform pg_temp.t(wrk,'العامل ما يشوف الحسابات','0','select 1 from public.expenses');

  -- تخصيص الصلاحيات
  perform pg_temp.t(dad,'العائلة ما تغير الصلاحيات','!not_allowed',format($q$select public.set_role_permission(%L,'worker','inventory.read',true)$q$,f));
  perform pg_temp.t(dad,'ولا تكتب في جدولها مباشرة','no',format($q$insert into public.farm_role_overrides(farm_id,id,role_id,permission_id,allowed) values (%L,'manager|camels.delete','manager','camels.delete',true)$q$,f));
  perform pg_temp.t(own,'المالك يفتح المخزون للعامل','ok',format($q$select public.set_role_permission(%L,'worker','inventory.read',true)$q$,f));
  perform pg_temp.t(wrk,'العامل صار يشوف المخزون','1','select 1 from public.inventory_items');
  perform pg_temp.t(own,'المالك يرجعها','ok',format($q$select public.set_role_permission(%L,'worker','inventory.read',false)$q$,f));
  perform pg_temp.t(wrk,'ورجع ما يشوفه','0','select 1 from public.inventory_items');
  perform pg_temp.t(own,'المالك يشيل الحسابات عن العائلة','ok',format($q$select public.set_role_permission(%L,'manager','finance.read',false)$q$,f));
  perform pg_temp.t(dad,'العائلة ما عادت تشوف الحسابات','0','select 1 from public.expenses');
  foreach t in array array['treatments.approve','members.manage','ownership.transfer','data.read','subscription.read'] loop
    perform pg_temp.t(own,'قيد أساسي ما يتغير: '||t,'!fixed_permission',format($q$select public.set_role_permission(%L,'manager',%L,true)$q$,f,t));
  end loop;
  insert into public.farm_role_overrides(farm_id,id,role_id,permission_id,allowed) values (f,'manager|treatments.approve','manager','treatments.approve',true);
  perform pg_temp.t(dad,'حتى لو انزرع في الجدول ما يشتغل','0',format($q$select 1 from public.my_permissions(%L) p where p='treatments.approve'$q$,f));
  perform pg_temp.t(own,'صلاحيات المالك ما تتغير','!bad_role',format($q$select public.set_role_permission(%L,'owner','finance.read',false)$q$,f));
  perform pg_temp.t(str,'الغريب ما يغير صلاحيات','!not_allowed',format($q$select public.set_role_permission(%L,'worker','finance.read',true)$q$,f));
  perform pg_temp.t(str,'الغريب ما عنده صلاحيات هني','0',format($q$select 1 from public.my_permissions(%L)$q$,f));
  select count(*) into n from public.audit_logs where farm_id=f and table_name='farm_role_overrides' and actor_id=own;
  insert into r(test,ok,got) values ('تغيير الصلاحيات ينسجل', n=4, n::text);

  foreach t in array array['training_programs','training_sessions','camel_measures','medical_records','medications','medication_logs','worker_files','attendance','inventory_items','inventory_moves','expenses','farm_role_overrides'] loop
    perform pg_temp.t(str,'الغريب ما يشوف '||t,'0',format('select 1 from public.%I where farm_id=%L',t,f));
  end loop;
  perform pg_temp.t(own,'المالك يحذف مطية عليها تشخيص ودواء','ok',$q$delete from public.camels where id='k1'$q$);
  select (select count(*) from public.medical_records where farm_id=f)+(select count(*) from public.medications where farm_id=f)+(select count(*) from public.medication_logs where farm_id=f) into n;
  insert into r(test,ok,got) values ('وينحذف ملفها الطبي معاها', n=0, n::text);
  select count(*) into n from public.inventory_moves where farm_id=f and camel_id is null; insert into r(test,ok,got) values ('وحركة المخزون تبقى', n=1, n::text);
end $$;
select count(*) filter (where ok) as passed, count(*) filter (where not coalesce(ok,false)) as failed, coalesce(jsonb_agg(jsonb_build_object('test',test,'got',got)) filter (where not coalesce(ok,false)),'[]') as failures from r;
rollback;
