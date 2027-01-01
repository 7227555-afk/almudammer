-- اختبار الصلاحيات. يشتغل على قاعدة فيها الجداول، ويتراجع عن كل شي في الأخير.
begin;
create temp table r(n int generated always as identity, test text, ok boolean, got text) on commit drop;
grant all on r to public;
-- يجرب أمر بحساب معين. want: 'ok' لازم ينجح ويأثر على سطر، 'no' لازم ينرفض أو ما يأثر على شي، أو رقم = عدد السطور
create function pg_temp.t(who uuid, test text, want text, q text) returns void language plpgsql as $$
declare c bigint := -1; e text := '';
begin
  perform set_config('request.jwt.claims', case when who is null then '' else json_build_object('sub', who, 'role', 'authenticated')::text end, true);
  begin
    if who is null then set local role anon; else set local role authenticated; end if;
    execute q; get diagnostics c = row_count;
  exception when others then e := sqlerrm; c := -1; end;
  reset role;
  insert into r(test, ok, got) values (test, case when want = 'ok' then c > 0 when want = 'no' then c < 1 when want like '!%' then e = substr(want, 2) else c = want::bigint end, case when e <> '' then e else c::text end);
end $$;
do $$
declare son uuid := gen_random_uuid(); dad uuid := gen_random_uuid(); wrk uuid := gen_random_uuid(); vet uuid := gen_random_uuid(); str uuid := gen_random_uuid();
  f uuid; g uuid; c1 text; c2 text; c3 text; c4 text; inv uuid; n bigint; tr uuid;
  procedure_note text;
begin
  insert into auth.users(id, email, raw_user_meta_data) select x.i, x.e||'-'||x.i||'@test.invalid', jsonb_build_object('full_name', x.e)
    from (values (son,'son'),(dad,'dad'),(wrk,'worker'),(vet,'vet'),(str,'stranger')) x(i,e);
  -- المالك ينشئ العزبة ويدعو
  perform set_config('request.jwt.claims', json_build_object('sub', son)::text, true);
  set local role authenticated;
  f := public.create_farm('عزبة الاختبار','العين','أبوظبي');
  select i.code, i.id into c1, inv from public.create_invitation(f,'manager','الوالد') i;
  select i.code into c2 from public.create_invitation(f,'worker','') i; select i.code into c3 from public.create_invitation(f,'vet','') i; select i.code into c4 from public.create_invitation(f,'manager','ملغية') i;
  reset role;
  perform set_config('request.jwt.claims', json_build_object('sub', str)::text, true);
  set local role authenticated; g := public.create_farm('عزبة الغريب'); reset role;

  perform pg_temp.t(dad, 'قبل الدعوة: ما يشوف العزبة', '0', format('select 1 from public.farms where id=%L', f));
  perform pg_temp.t(dad, 'رمز غلط ينرفض', '!invalid_code', $q$select public.accept_invitation('AAAA-BBBB-CCCC')$q$);
  perform pg_temp.t(dad, 'الوالد يقبل الدعوة', 'ok', format('select public.accept_invitation(%L)', lower(c1)));
  perform pg_temp.t(str, 'الرمز ما يشتغل مرتين', '!invalid_code', format('select public.accept_invitation(%L)', c1));
  perform pg_temp.t(wrk, 'العامل يقبل', 'ok', format('select public.accept_invitation(%L)', c2));
  perform pg_temp.t(vet, 'البيطري يقبل', 'ok', format('select public.accept_invitation(%L)', c3));
  perform pg_temp.t(dad, 'العضو ما يقبل دعوة ثانية لنفس العزبة', '!already_member', format('select public.accept_invitation(%L)', c4));
  perform pg_temp.t(son, 'المالك يلغي دعوة', 'ok', format('select public.revoke_invitation(id) from public.farm_invitations where farm_id=%L and label=%L', f, 'ملغية'));
  perform pg_temp.t(str, 'الدعوة الملغية ما تشتغل', '!invalid_code', format('select public.accept_invitation(%L)', c4));

  -- المطايا: الاثنين يشوفون ويعدلون
  perform pg_temp.t(son, 'المالك يضيف مطية', 'ok', format($q$insert into public.camels(farm_id,id,name) values (%L,'k1','ريم')$q$, f));
  perform pg_temp.t(dad, 'الوالد يشوفها', '1', 'select 1 from public.camels');
  perform pg_temp.t(dad, 'الوالد يعدلها', 'ok', $q$update public.camels set name='الريم' where id='k1'$q$);
  perform pg_temp.t(dad, 'الوالد يضيف مطية', 'ok', format($q$insert into public.camels(farm_id,id,name) values (%L,'k2','شاهين')$q$, f));
  perform pg_temp.t(son, 'المالك يشوف إضافة الوالد', '2', 'select 1 from public.camels');
  perform pg_temp.t(dad, 'الوالد ما يحذف مطية', 'no', $q$delete from public.camels where id='k1'$q$);
  perform pg_temp.t(dad, 'الوالد يضيف سباق', 'ok', format($q$insert into public.races(farm_id,id,camel_id,race_date) values (%L,'r1','k1','2027-01-16')$q$, f));
  perform pg_temp.t(dad, 'الوالد يغير الأكل', 'ok', format($q$insert into public.feeding_plans(farm_id,id,meals) values (%L,'لقايا','{}')$q$, f));
  perform pg_temp.t(dad, 'الوالد يضيف مصروف', 'ok', format($q$insert into public.expenses(farm_id,id,spent_on,amount) values (%L,'e1','2027-01-01',50)$q$, f));
  perform pg_temp.t(dad, 'الوالد ما يرسل دعوة', '!not_allowed', format($q$select public.create_invitation(%L,'manager','')$q$, f));
  perform pg_temp.t(dad, 'الوالد ما يشوف الدعوات', '0', 'select id from public.farm_invitations');
  perform pg_temp.t(dad, 'الوالد ما يشيل عضو', '!not_allowed', format('select public.remove_member(%L,%L)', f, wrk));
  perform pg_temp.t(dad, 'الوالد ما يشيل المالك', '!not_allowed', format('select public.remove_member(%L,%L)', f, son));
  perform pg_temp.t(dad, 'الوالد ما يرفع دوره', '!not_allowed', format($q$select public.set_member_role(%L,%L,'vet')$q$, f, dad));
  perform pg_temp.t(dad, 'الوالد ما يعدل العضوية مباشرة', 'no', $q$update public.farm_members set role_id='owner'$q$);
  perform pg_temp.t(dad, 'الوالد ما يغير مالك العزبة', 'no', format('update public.farms set owner_id=%L', dad));
  perform pg_temp.t(dad, 'الوالد ما يغير اسم العزبة', 'no', $q$update public.farms set name='x'$q$);
  perform pg_temp.t(dad, 'الوالد ما يشوف الاشتراك', '0', 'select 1 from public.subscriptions');
  perform pg_temp.t(son, 'المالك يشوف الاشتراك', '1', 'select 1 from public.subscriptions');
  perform pg_temp.t(son, 'المالك ما يعدل الاشتراك من التطبيق', 'no', $q$update public.subscriptions set plan='pro'$q$);
  perform pg_temp.t(dad, 'الوالد ما ينقل الملكية', '!not_allowed', format('select public.request_ownership_transfer(%L,%L)', f, dad));

  -- العامل
  perform pg_temp.t(wrk, 'العامل يشوف المطايا', '2', 'select 1 from public.camels');
  perform pg_temp.t(wrk, 'العامل ما يعدل مطية', 'no', $q$update public.camels set name='x'$q$);
  perform pg_temp.t(wrk, 'العامل يسجل الأكل', 'ok', format($q$insert into public.feeding_logs(farm_id,id,camel_id,log_date,am) values (%L,'d1','k1','2027-01-01','all')$q$, f));
  perform pg_temp.t(wrk, 'العامل ما يشوف المصاريف', '0', 'select 1 from public.expenses');
  perform pg_temp.t(wrk, 'العامل ما يشوف السجل', '0', 'select 1 from public.audit_logs');

  -- العلاج للبيطري بس
  perform pg_temp.t(dad, 'الوالد يضيف فحص', 'ok', format($q$insert into public.health_reports(farm_id,id,camel_id,kind,report_date) values (%L,'h1','k1','full','2027-01-01')$q$, f));
  perform pg_temp.t(wrk, 'العامل ما يشوف الفحوصات', '0', 'select 1 from public.health_reports');
  perform pg_temp.t(dad, 'الوالد ما يعتمد فحص', '!vet_only', $q$update public.health_reports set status='approved' where id='h1'$q$);
  perform pg_temp.t(son, 'حتى المالك ما يعتمد', '!vet_only', $q$update public.health_reports set status='clear' where id='h1'$q$);
  perform pg_temp.t(son, 'المالك ما يضيف علاج', 'no', format($q$insert into public.treatments(farm_id,id,camel_id,approved_on,name,dose,times,days) values (%L,'h1','k1','2027-01-01','x','x',1,1)$q$, f));
  perform pg_temp.t(vet, 'البيطري يعتمد', 'ok', $q$update public.health_reports set status='approved', decided_on='2027-01-01' where id='h1'$q$);
  perform pg_temp.t(vet, 'البيطري يضيف علاج', 'ok', format($q$insert into public.treatments(farm_id,id,camel_id,approved_on,name,dose,times,days) values (%L,'h1','k1','2027-01-01','x','x',1,1)$q$, f));
  perform pg_temp.t(son, 'المالك ما يغير جرعة معتمدة', 'no', $q$update public.treatments set dose='زيادة'$q$);
  perform pg_temp.t(son, 'المالك ما يغير قيم فحص معتمد', '!vet_only', $q$update public.health_reports set vals='[1]' where id='h1'$q$);
  perform pg_temp.t(wrk, 'العامل يشوف العلاج المعتمد', '1', 'select 1 from public.treatments');
  perform pg_temp.t(vet, 'البيطري ما يعدل مطية', 'no', $q$update public.camels set name='x'$q$);
  perform pg_temp.t(vet, 'البيطري ما يشوف المصاريف', '0', 'select 1 from public.expenses');

  -- الغريب
  perform pg_temp.t(str, 'الغريب ما يشوف المطايا', '0', 'select 1 from public.camels');
  perform pg_temp.t(str, 'الغريب ما يشوف العزبة', '0', format('select 1 from public.farms where id=%L', f));
  perform pg_temp.t(str, 'الغريب ما يشوف الأعضاء', '0', format('select 1 from public.farm_members where farm_id=%L', f));
  perform pg_temp.t(str, 'الغريب ما يشوف الأسماء', '1', 'select 1 from public.users');
  perform pg_temp.t(str, 'الغريب ما يشوف السجل', '0', format('select 1 from public.audit_logs where farm_id=%L', f));
  perform pg_temp.t(str, 'الغريب ما يضيف في العزبة', 'no', format($q$insert into public.camels(farm_id,id,name) values (%L,'z1','دخيل')$q$, f));
  perform pg_temp.t(str, 'الغريب ما يعدل', 'no', $q$update public.camels set name='x'$q$);
  perform pg_temp.t(str, 'الغريب ما يحذف', 'no', 'delete from public.camels');
  perform pg_temp.t(str, 'الغريب ما يعرف رقم التعديل', '!not_allowed', format('select public.farm_revision(%L)', f));
  perform pg_temp.t(str, 'الغريب ما يضيف نفسه عضو', 'no', format($q$insert into public.farm_members(farm_id,user_id,role_id) values (%L,%L,'manager')$q$, f, str));
  perform pg_temp.t(str, 'الغريب ما يربط سباق بمطية عزبة ثانية', 'no', format($q$insert into public.races(farm_id,id,camel_id,race_date) values (%L,'zz','k1','2027-01-01')$q$, g));
  perform pg_temp.t(dad, 'ما ينقل مطية لعزبة ثانية', 'no', format($q$update public.camels set farm_id=%L where id='k1'$q$, g));
  perform pg_temp.t(null, 'بدون دخول: ولا شي', '!permission denied for table camels', 'select 1 from public.camels');
  perform pg_temp.t(null, 'بدون دخول: ما ينشئ عزبة', 'no', $q$select public.create_farm('x')$q$);
  perform pg_temp.t(son, 'بصمة الرمز ما تنقرا', 'no', 'select code_hash from public.farm_invitations');

  -- السجل
  perform pg_temp.t(son, 'السجل يعرف من عدل الاسم', '1', format($q$select 1 from public.audit_logs where farm_id=%L and table_name='camels' and action='update' and actor_id=%L and changed=array['name'] and old_data->>'name'='ريم' and new_data->>'name'='الريم'$q$, f, dad));
  perform pg_temp.t(son, 'المالك ما يعدل السجل', 'no', $q$update public.audit_logs set actor_name='x'$q$);
  perform pg_temp.t(son, 'المالك ما يحذف السجل', 'no', 'delete from public.audit_logs');
  begin update public.audit_logs set actor_name='x'; insert into r(test,ok,got) values ('حتى مدير القاعدة ما يعدل السجل', false, '');
  exception when others then insert into r(test,ok,got) values ('حتى مدير القاعدة ما يعدل السجل', true, sqlerrm); end;
  perform pg_temp.t(dad, 'ما ينتحل اسم غيره في التعديل', 'ok', format($q$update public.camels set coat='صفراء', updated_by=%L, created_by=%L where id='k2'$q$, son, str));
  select count(*) into n from public.camels where farm_id=f and id='k2' and updated_by=dad and created_by=dad;
  insert into r(test,ok,got) values ('القاعدة تكتب المعدل الحقيقي', n=1, n::text);

  -- نقل الملكية
  perform pg_temp.t(son, 'المالك ما يطلع من عزبته', '!owner_cannot_leave', format('select public.remove_member(%L,%L)', f, son));
  perform pg_temp.t(son, 'ما ينقلها لعامل', '!must_be_family', format('select public.request_ownership_transfer(%L,%L)', f, wrk));
  perform pg_temp.t(son, 'يطلب النقل للوالد', 'ok', format('select public.request_ownership_transfer(%L,%L)', f, dad));
  select id into tr from public.ownership_transfers where farm_id=f and status='pending';
  perform pg_temp.t(son, 'المالك ما يوافق بدال الوالد', '!not_allowed', format('select public.respond_ownership_transfer(%L,true)', tr));
  perform pg_temp.t(dad, 'الوالد يوافق', 'ok', format('select public.respond_ownership_transfer(%L,true)', tr));
  select count(*) into n from public.farm_members m join public.farms x on x.id=m.farm_id and x.owner_id=m.user_id where m.farm_id=f and m.role_id='owner' and m.user_id=dad;
  insert into r(test,ok,got) values ('الوالد صار المالك', n=1, n::text);
  perform pg_temp.t(son, 'المالك القديم صار عائلة', '!not_allowed', format($q$select public.create_invitation(%L,'manager','')$q$, f));

  -- إلغاء العضوية
  perform pg_temp.t(dad, 'المالك اليديد يشيل العامل', 'ok', format('select public.remove_member(%L,%L)', f, wrk));
  perform pg_temp.t(wrk, 'المشيول ما يشوف شي', '0', 'select 1 from public.camels');
  perform pg_temp.t(wrk, 'المشيول ما يسجل شي', 'no', $q$update public.feeding_logs set am='part'$q$);
  select count(*) into n from public.audit_logs where farm_id=f and actor_id=wrk and table_name='feeding_logs';
  insert into r(test,ok,got) values ('سجلات المشيول باقية', n=1, n::text);
  select count(*) into n from public.farm_members where farm_id=f and user_id=dad; insert into r(test,ok,got) values ('عضوية وحدة لكل مستخدم', n=1, n::text);
  select count(*) into n from public.subscriptions where farm_id=f; insert into r(test,ok,got) values ('اشتراك واحد للعزبة', n=1, n::text);
  perform pg_temp.t(dad, 'حساب واحد في أكثر من عزبة', 'ok', $q$select public.create_farm('عزبة ثانية')$q$);
  perform pg_temp.t(dad, 'يشوف عزبتين', '2', 'select 1 from public.farms');
end $$;
select count(*) filter (where ok) as passed, count(*) filter (where not coalesce(ok,false)) as failed, coalesce(jsonb_agg(jsonb_build_object('test',test,'got',got)) filter (where not coalesce(ok,false)),'[]') as failures from r;
rollback;
