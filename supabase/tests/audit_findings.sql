-- مراجعة المرحلة الثانية: كل سطر يثبت ثغرة أو خطر. يفشل على الكود قبل التصحيح، وينجح بعده. يتراجع عن كل شي.
begin;
create temp table r(n int generated always as identity, test text, ok boolean, got text) on commit drop; grant all on r to public;
create function pg_temp.t(who uuid, test text, want text, q text) returns void language plpgsql as $$
declare c bigint := -1; e text := '';
begin
  perform set_config('request.jwt.claims', json_build_object('sub', who, 'role', 'authenticated')::text, true);
  begin set local role authenticated; execute q; get diagnostics c = row_count; exception when others then e := sqlerrm; c := -1; end; reset role;
  insert into r(test, ok, got) values (test, case when want = 'ok' then c > 0 when want = 'no' then c < 1 else c = want::bigint end, case when e <> '' then e else c::text end);
end $$;
create function pg_temp.c(test text, good boolean, got text default '') returns void language sql as $$ insert into r(test, ok, got) values (test, coalesce(good, false), got) $$;
do $$
declare own uuid := gen_random_uuid(); dad uuid := gen_random_uuid(); wrk uuid := gen_random_uuid(); vet uuid := gen_random_uuid(); trn uuid := gen_random_uuid(); str uuid := gen_random_uuid(); u uuid;
  f uuid; g uuid; cd text[]; t text; i int := 0; img constant text := 'data:image/png;base64,AAAA'; v_n bigint; v_t text;
begin
  insert into auth.users(id, email, raw_user_meta_data) select x, x||'@test.invalid', '{"full_name":"x"}' from unnest(array[own,dad,wrk,vet,trn,str]) x;
  perform set_config('request.jwt.claims', json_build_object('sub', own)::text, true); set local role authenticated; f := public.create_farm('المراجعة');
  foreach t in array array['manager','worker','vet','trainer'] loop cd := cd || (select x.code from public.create_invitation(f, t, '') x); end loop; reset role;
  foreach u in array array[dad,wrk,vet,trn] loop i := i + 1; perform set_config('request.jwt.claims', json_build_object('sub', u)::text, true); set local role authenticated; perform public.accept_invitation(cd[i]); reset role; end loop;
  perform set_config('request.jwt.claims', json_build_object('sub', str)::text, true); set local role authenticated; g := public.create_farm('الثانية'); reset role;
  insert into public.camels(farm_id,id,name) values (f,'k1','ريم'),(f,'k2','شاهين'),(g,'z1','غريبة');
  insert into public.workers(farm_id,id,name) values (f,'w1','أنور'),(g,'w9','غريب');
  insert into public.training_programs(farm_id,id,name,start_on) values (g,'gp','برنامج الثانية','2027-01-01'),(f,'fp','برنامجنا','2027-01-01');
  insert into public.photos(farm_id,id,data) values (f,'pcam',img),(f,'plab',img||'AAAA'),(f,'pray',img||'BBBB');
  update public.camels set photo_id='pcam' where farm_id=f and id='k1';

  -- العلاقات
  perform pg_temp.t(own,'جلسة ببرنامج عزبة ثانية تنرفض','no',format($q$insert into public.training_sessions(farm_id,id,camel_id,done_on,type,program_id) values (%L,'s1','k1','2027-01-01','x','gp')$q$,f));
  perform pg_temp.t(own,'جلسة ببرنامج من نفس العزبة تنقبل','ok',format($q$insert into public.training_sessions(farm_id,id,camel_id,done_on,type,program_id) values (%L,'s2','k1','2027-01-01','x','fp')$q$,f));
  perform pg_temp.t(own,'جلسة بدون برنامج تنقبل (صيغة التطبيق المنشور)','ok',format($q$insert into public.training_sessions(farm_id,id,camel_id,done_on,type,program_id) values (%L,'s3','k1','2027-01-01','x','')$q$,f));
  perform pg_temp.t(own,'برنامج فيه مطية غريبة','ok',format($q$insert into public.training_programs(farm_id,id,name,start_on,camel_ids) values (%L,'p2','x','2027-01-01','["k1","z1","k1",5]')$q$,f));
  select camel_ids::text into v_t from public.training_programs where farm_id=f and id='p2'; perform pg_temp.c('والمطية الغريبة ما تنربط', v_t = '["k1"]', v_t);
  perform pg_temp.t(own,'راحة تخلص قبل التمرين تنرفض','no',format($q$insert into public.training_sessions(farm_id,id,camel_id,done_on,type,rest_until) values (%L,'s4','k1','2027-01-05','x','2027-01-01')$q$,f));
  perform pg_temp.t(own,'مصروف باسم عامل مب موجود ينرفض','no',format($q$insert into public.expenses(farm_id,id,spent_on,amount,worker_id) values (%L,'e0','2027-01-01',5,'w9')$q$,f));

  -- الطب
  perform pg_temp.t(own,'فحص ينتظر البيطري','ok',format($q$insert into public.health_reports(farm_id,id,camel_id,kind,report_date,photo_id) values (%L,'h1','k1','full','2027-01-01','plab')$q$,f));
  perform pg_temp.t(dad,'غير البيطري ما يكتب تاريخ قرار مع الإضافة','no',format($q$insert into public.health_reports(farm_id,id,camel_id,kind,report_date,decided_on) values (%L,'h2','k1','full','2027-01-01','2027-01-01')$q$,f));
  perform pg_temp.t(vet,'البيطري يعتمد','ok',$q$update public.health_reports set status='approved', decided_on='2027-01-01' where id='h1'$q$);
  perform pg_temp.t(vet,'ويكتب العلاج','ok',format($q$insert into public.treatments(farm_id,id,camel_id,approved_on,name,dose,times,days) values (%L,'h1','k1','2027-01-01','x','x',1,1)$q$,f));
  perform pg_temp.t(own,'المالك ما يحذف فحص معتمد (كان يحذف العلاج معاه)','no',$q$delete from public.health_reports where id='h1'$q$);
  select count(*) into v_n from public.treatments where farm_id=f; perform pg_temp.c('والعلاج المعتمد باقي', v_n = 1, v_n::text);
  perform pg_temp.t(dad,'ما ينتغير تاريخ فحص معتمد','no',$q$update public.health_reports set report_date='2020-01-01' where id='h1'$q$);
  perform pg_temp.t(dad,'ولا صورته ولا نتيجة البراز','no',$q$update public.health_reports set photo_id='', fecal='سالب' where id='h1'$q$);
  perform pg_temp.t(vet,'البيطري يسجل حساسية','ok',format($q$insert into public.medical_records(farm_id,id,camel_id,kind,on_date,title) values (%L,'al','k1','allergy','2027-01-01','بنسلين')$q$,f));
  perform pg_temp.t(vet,'وأشعة','ok',format($q$insert into public.medical_records(farm_id,id,camel_id,kind,on_date,title,photo_ids) values (%L,'im','k1','diagnosis','2027-01-01','كسر','["pray"]')$q$,f));
  perform pg_temp.t(trn,'المضمّر ما يقفل حساسية كتبها البيطري','no',$q$update public.medical_records set status='closed' where id='al'$q$);
  perform pg_temp.t(trn,'ولا يحذفها','no',$q$delete from public.medical_records where id='al'$q$);
  perform pg_temp.t(dad,'ما تنحذف صورة تشخيص البيطري','no',$q$delete from public.photos where id='pray'$q$);
  perform pg_temp.t(wrk,'العامل يشوف صورة المطية','1',$q$select 1 from public.photos where id='pcam'$q$);
  perform pg_temp.t(wrk,'العامل ما يشوف صور التحاليل والأشعة','0',$q$select 1 from public.photos where id in ('plab','pray')$q$);
  perform pg_temp.t(trn,'المضمّر يشوفها لأن عنده مشاهدة الصحة','2',$q$select 1 from public.photos where id in ('plab','pray')$q$);
  perform pg_temp.t(vet,'فترة سحب قبل بداية الدواء تنرفض','no',format($q$insert into public.medications(farm_id,id,camel_id,name,dose,times,days,start_on,withdraw_until,withdraw_source) values (%L,'m0','k1','x','x',1,1,'2027-01-10','2027-01-01','نشرة')$q$,f));
  perform pg_temp.t(vet,'دواء سليم','ok',format($q$insert into public.medications(farm_id,id,camel_id,name,dose,times,days,start_on) values (%L,'m1','k1','x','x',1,3,current_date)$q$,f));
  perform pg_temp.t(wrk,'إعطاء دواء قبل بدايته ينرفض','no',format($q$insert into public.medication_logs(farm_id,id,medication_id,log_date) values (%L,'l0','m1',current_date-5)$q$,f));
  perform pg_temp.t(wrk,'إعطاء دواء باسم عامل غريب ينرفض','no',format($q$insert into public.medication_logs(farm_id,id,medication_id,log_date,worker_id) values (%L,'l0','m1',current_date,'w9')$q$,f));
  perform pg_temp.t(wrk,'إعطاء الدواء العادي ينقبل','ok',format($q$insert into public.medication_logs(farm_id,id,medication_id,log_date,worker_id) values (%L,'l1','m1',current_date,'w1')$q$,f));

  -- المخزون
  perform pg_temp.t(dad,'صنف برصيد 5','ok',format($q$insert into public.inventory_items(farm_id,id,name,quantity,price) values (%L,'i1','شعير',5,2)$q$,f));
  perform pg_temp.t(dad,'صرف 10 من 5 ينرفض','no',format($q$insert into public.inventory_moves(farm_id,id,item_id,moved_on,kind,qty) values (%L,'v1','i1','2027-01-01','out',10)$q$,f));
  perform pg_temp.t(dad,'دخول 5','ok',format($q$insert into public.inventory_moves(farm_id,id,item_id,moved_on,kind,qty) values (%L,'v2','i1','2027-01-01','in',5)$q$,f));
  perform pg_temp.t(dad,'صرف 8 من 10','ok',format($q$insert into public.inventory_moves(farm_id,id,item_id,moved_on,kind,qty) values (%L,'v3','i1','2027-01-01','out',8)$q$,f));
  select cost::text into v_t from public.inventory_moves where farm_id=f and id='v3'; perform pg_temp.c('تكلفة الصرف تثبت وقت الصرف', v_t::numeric = 16, v_t);
  perform pg_temp.t(dad,'حذف الدخول اللي يسوي الرصيد سالب ينرفض','no',$q$delete from public.inventory_moves where id='v2'$q$);
  perform pg_temp.t(dad,'تعديل الصرف فوق الموجود ينرفض','no',$q$update public.inventory_moves set qty=11 where id='v3'$q$);
  perform pg_temp.t(dad,'تقليل الرصيد الافتتاحي لين يصير سالب ينرفض','no',$q$update public.inventory_items set quantity=0 where id='i1'$q$);
  perform pg_temp.t(dad,'دفعة وحدة تطلع أكثر من الموجود تنرفض كلها','no',format($q$insert into public.inventory_moves(farm_id,id,item_id,moved_on,kind,qty) values (%L,'v4','i1','2027-01-01','out',1),(%1$L,'v5','i1','2027-01-01','out',1),(%1$L,'v6','i1','2027-01-01','out',1)$q$,f));
  perform pg_temp.t(dad,'صنف عليه حركات ما ينحذف','no',$q$delete from public.inventory_items where id='i1'$q$);

  -- الصلاحيات
  perform pg_temp.t(own,'سباق','ok',format($q$insert into public.races(farm_id,id,camel_id,race_date) values (%L,'r1','k1','2027-01-01')$q$,f));
  perform pg_temp.t(trn,'المضمّر ما يكتب مبلغ جائزة','no',$q$update public.races set prize=900 where id='r1'$q$);
  perform pg_temp.t(trn,'لكن يكتب المركز','ok',$q$update public.races set position='2' where id='r1'$q$);
  perform pg_temp.t(own,'مصروف','ok',format($q$insert into public.expenses(farm_id,id,spent_on,amount,category) values (%L,'e1','2027-01-01',777,'x')$q$,f));
  perform pg_temp.t(own,'نشيل الحسابات عن العائلة','ok',format($q$select public.set_role_permission(%L,'manager','finance.read',false)$q$,f));
  perform pg_temp.t(dad,'ما تشوف المبالغ من سجل العمليات','0',$q$select 1 from public.audit_logs where table_name='expenses'$q$);
  perform pg_temp.t(dad,'ولا تكتب مصروف وهي ما تشوفه','no',format($q$insert into public.expenses(farm_id,id,spent_on,amount) values (%L,'e2','2027-01-01',5)$q$,f));
  perform pg_temp.t(own,'نفتح سجل العمليات للعامل','ok',format($q$select public.set_role_permission(%L,'worker','audit.read',true)$q$,f));
  perform pg_temp.t(wrk,'ما يشوف التشخيص من السجل','0',$q$select 1 from public.audit_logs where table_name in ('medical_records','health_reports')$q$);
  perform pg_temp.t(wrk,'ويشوف تعديلات المطايا بس','ok',$q$select 1 from public.audit_logs where table_name='camels'$q$);
  perform pg_temp.t(own,'المالك يشوف السجل كامل','ok',$q$select 1 from public.audit_logs where table_name='medical_records'$q$);

  -- حذف العامل ما يمسح راتبه وحضوره
  insert into public.workers(farm_id,id,name) values (f,'w5','سليم'),(f,'w6','بدون سجل'); insert into public.worker_files(farm_id,id,job) values (f,'w5','عامل'); insert into public.attendance(farm_id,id,worker_id,on_date,status) values (f,'w5|2027-01-01','w5','2027-01-01','present');
  perform pg_temp.t(trn,'المضمر ما يحذف عامل عليه ملف وحضور','no',$q$delete from public.workers where id='w5'$q$);
  select count(*) into v_n from public.attendance where farm_id=f and id='w5|2027-01-01'; perform pg_temp.c('وحضور العامل باقي', v_n=1, v_n::text);
  perform pg_temp.t(own,'ولا المالك يحذفه، يأرشفه','no',$q$delete from public.workers where id='w5'$q$);
  perform pg_temp.t(trn,'عامل بدون سجل ينحذف','ok',$q$delete from public.workers where id='w6'$q$);

  -- كل تغيير طبي مسجل: إضافة وتعديل وحذف
  perform pg_temp.t(vet,'البيطري يعدل دواء','ok',$q$update public.medications set dose='y' where id='m1'$q$); perform pg_temp.t(vet,'ويحذفه','ok',$q$delete from public.medications where id='m1'$q$);
  select string_agg(action, ',' order by id) into v_t from public.audit_logs where farm_id=f and table_name='medications' and row_id='m1'; perform pg_temp.c('السجل فيه الثلاث عمليات', v_t='insert,update,delete', v_t);
  select count(*) into v_n from public.audit_logs where farm_id=f and table_name='medications' and action='update' and old_data->>'dose'='x' and new_data->>'dose'='y' and actor_id=vet; perform pg_temp.c('ومعاها القيمة قبل وبعد ومنو سواها', v_n=1, v_n::text);
  select count(*) into v_n from unnest(array['health_reports','treatments','treatment_logs','treatment_assignments','medical_records','medications','medication_logs','camel_notes','camel_weights','camel_measures','photos']) x where (select count(*) from pg_trigger g2 where g2.tgrelid=('public.'||x)::regclass and g2.tgname='audit' and g2.tgenabled='O' and (g2.tgtype & 28)=28)=0;
  perform pg_temp.c('كل جدول طبي عليه سجل للإضافة والتعديل والحذف', v_n=0, v_n::text);
end $$;
select count(*) filter (where ok) as passed, count(*) filter (where not ok) as failed, coalesce(jsonb_agg(jsonb_build_object('test',test,'got',got) order by n) filter (where not ok),'[]') as failures from r;
rollback;
