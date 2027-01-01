-- الشات والأوامر والملاحظات: منو يشوف، ومنو يرسل، وأمر الدواء، والعزل بين العزب. يتراجع عن كل شي.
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
declare own uuid := gen_random_uuid(); dad uuid := gen_random_uuid(); wa uuid := gen_random_uuid(); wb uuid := gen_random_uuid(); vet uuid := gen_random_uuid(); trn uuid := gen_random_uuid(); str uuid := gen_random_uuid(); u uuid;
  f uuid; g uuid; cd text[]; t text; i int := 0; v_n bigint; v_t text; au constant text := 'data:audio/mp4;base64,AAAA';
begin
  insert into auth.users(id, email, raw_user_meta_data) select x, x||'@test.invalid', '{"full_name":"اسم"}' from unnest(array[own,dad,wa,wb,vet,trn,str]) x;
  perform set_config('request.jwt.claims', json_build_object('sub', own)::text, true); set local role authenticated; f := public.create_farm('الشات');
  foreach t in array array['manager','worker','worker','vet','trainer'] loop cd := cd || (select x.code from public.create_invitation(f, t, '') x); end loop; reset role;
  foreach u in array array[dad,wa,wb,vet,trn] loop i := i + 1; perform set_config('request.jwt.claims', json_build_object('sub', u)::text, true); set local role authenticated; perform public.accept_invitation(cd[i]); reset role; end loop;
  perform set_config('request.jwt.claims', json_build_object('sub', str)::text, true); set local role authenticated; g := public.create_farm('الثانية'); reset role;
  insert into public.camels(farm_id,id,name) values (f,'k1','ريم'),(f,'k2','شاهين'),(g,'z1','غريبة');

  -- الإرسال
  perform pg_temp.t(own,'المالك يرسل للعامل','ok',format($q$insert into public.chat_messages(farm_id,id,peer,kind,code,camel_id) values (%L,'m1',%L,'cmd','wash','k1')$q$,f,wa));
  perform pg_temp.t(wa,'العامل يرسل في محادثته','ok',format($q$insert into public.chat_messages(farm_id,id,peer,kind,code,camel_id) values (%L,'m2',%L,'cmd','limp','k1')$q$,f,wa));
  perform pg_temp.t(wa,'العامل ما يرسل في محادثة عامل ثاني','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,body) values (%L,'x1',%L,'text','x')$q$,f,wb));
  perform pg_temp.t(wa,'العامل ما يرسل للبيطري','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,body) values (%L,'x2',%L,'text','x')$q$,f,vet));
  perform pg_temp.t(vet,'البيطري يرسل في محادثته','ok',format($q$insert into public.chat_messages(farm_id,id,peer,kind,body) values (%L,'m3',%L,'text','الفحص زين')$q$,f,vet));
  perform pg_temp.t(vet,'البيطري ما يرسل للعامل','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,body) values (%L,'x3',%L,'text','x')$q$,f,wa));
  perform pg_temp.t(trn,'المضمر ما يرسل للعامل افتراضياً','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,body) values (%L,'x4',%L,'text','x')$q$,f,wa));
  perform pg_temp.t(own,'ما في محادثة مع غير العامل والبيطري','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,body) values (%L,'x5',%L,'text','x')$q$,f,dad));
  perform pg_temp.t(str,'الغريب ما يرسل','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,body) values (%L,'x6',%L,'text','x')$q$,f,wa));
  perform pg_temp.t(own,'مطية عزبة ثانية تنرفض','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,body,camel_id) values (%L,'x7',%L,'text','x','z1')$q$,f,wa));
  perform pg_temp.t(wa,'اسم المرسل ورقمه من القاعدة','ok',format($q$insert into public.chat_messages(farm_id,id,peer,sender,sender_name,channel,kind,body,answer,heard_at) values (%L,'m4',%L,%L,'المالك','vet','text','تزوير','done',now())$q$,f,wa,own));
  select count(*) into v_n from public.chat_messages where id='m4' and sender=wa and sender_name='اسم' and channel='worker' and answer is null and heard_at is null; perform pg_temp.c('والتزوير ما ينفع', v_n=1);

  -- القراءة
  perform pg_temp.t(own,'المالك يشوف كل المحادثات','4','select 1 from public.chat_messages');
  perform pg_temp.t(dad,'والعائلة بعد','4','select 1 from public.chat_messages');
  perform pg_temp.t(wa,'العامل يشوف محادثته بس','3','select 1 from public.chat_messages');
  perform pg_temp.t(wb,'عامل ثاني ما يشوفها','0','select 1 from public.chat_messages');
  perform pg_temp.t(vet,'البيطري يشوف محادثته بس','1','select 1 from public.chat_messages');
  perform pg_temp.t(trn,'المضمر ما يشوف','0','select 1 from public.chat_messages');
  perform pg_temp.t(str,'الغريب ما يشوف','0','select 1 from public.chat_messages');

  -- ما تنعدل ولا تنحذف
  perform pg_temp.t(own,'الرسالة ما تنعدل','no',$q$update public.chat_messages set body='x' where id='m4'$q$);
  perform pg_temp.t(own,'ولا تنحذف','no',$q$delete from public.chat_messages where id='m4'$q$);

  -- سمعها والجواب
  perform pg_temp.t(own,'المرسل ما يعلّمها مسموعة','ok',format($q$select public.chat_heard(%L,array['m1'])$q$,f)); select count(*) into v_n from public.chat_messages where id='m1' and heard_at is null; perform pg_temp.c('فتبقى غير مسموعة', v_n=1);
  perform pg_temp.t(wb,'عامل ثاني ما يعلّمها','ok',format($q$select public.chat_heard(%L,array['m1'])$q$,f)); select count(*) into v_n from public.chat_messages where id='m1' and heard_at is null; perform pg_temp.c('فتبقى غير مسموعة بعد', v_n=1);
  perform pg_temp.t(wa,'العامل يسمعها','ok',format($q$select public.chat_heard(%L,array['m1'])$q$,f)); select count(*) into v_n from public.chat_messages where id='m1' and heard_at is not null; perform pg_temp.c('وتنعلم مسموعة', v_n=1);
  perform pg_temp.t(wb,'عامل ثاني ما يجاوب','no',format($q$select public.chat_answer(%L,'m1','done')$q$,f));
  perform pg_temp.t(own,'المالك ما يجاوب عن العامل','no',format($q$select public.chat_answer(%L,'m1','done')$q$,f));
  perform pg_temp.t(wa,'العامل يجاوب','ok',format($q$select public.chat_answer(%L,'m1','done')$q$,f));
  perform pg_temp.t(wa,'ما يجاوب على رسالته','no',format($q$select public.chat_answer(%L,'m2','done')$q$,f));
  perform pg_temp.t(wa,'جواب غلط ينرفض','no',format($q$select public.chat_answer(%L,'m1','x')$q$,f));

  -- الملفات
  perform pg_temp.t(wa,'العامل يرفع صوت','ok',format($q$insert into public.chat_files(farm_id,id,scope,peer,data,seconds) values (%L,'f1','chat',%L,%L,5)$q$,f,wa,au));
  perform pg_temp.t(wa,'ويرسله','ok',format($q$insert into public.chat_messages(farm_id,id,peer,kind,file_id) values (%L,'m5',%L,'voice','f1')$q$,f,wa));
  perform pg_temp.t(own,'المالك يسمعه','1',$q$select 1 from public.chat_files where id='f1'$q$);
  perform pg_temp.t(wb,'عامل ثاني ما يسمعه','0',$q$select 1 from public.chat_files where id='f1'$q$);
  perform pg_temp.t(vet,'البيطري ما يسمعه','0',$q$select 1 from public.chat_files where id='f1'$q$);
  perform pg_temp.t(str,'الغريب ما يسمعه','0',$q$select 1 from public.chat_files where id='f1'$q$);
  perform pg_temp.t(own,'صوت العامل ما ينلصق في محادثة ثانية','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,file_id) values (%L,'x8',%L,'voice','f1')$q$,f,wb));
  perform pg_temp.t(wa,'صوت بدون ملف ينرفض','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind) values (%L,'x9',%L,'voice')$q$,f,wa));
  perform pg_temp.t(wa,'ملف مب صوت ولا صورة ينرفض','no',format($q$insert into public.chat_files(farm_id,id,scope,peer,data) values (%L,'f2','chat',%L,'data:text/html;base64,AAAA')$q$,f,wa));
  update public.chat_files set created_at = now() - interval '91 days' where id='f1';
  perform pg_temp.t(wa,'رفع يديد بعد 90 يوم','ok',format($q$insert into public.chat_files(farm_id,id,scope,peer,data) values (%L,'f3','chat',%L,%L)$q$,f,wa,au));
  select count(*) into v_n from public.chat_messages m where m.id='m5' and m.file_id is null and not exists (select 1 from public.chat_files x where x.id='f1'); perform pg_temp.c('الصوت القديم ينمسح والرسالة تبقى', v_n=1);

  -- الدواء
  perform pg_temp.t(own,'أمر دواء بدون وصفة ينرفض','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,code,camel_id) values (%L,'d1',%L,'cmd','med','k1')$q$,f,wa));
  insert into public.medications(farm_id,id,camel_id,name,dose,times,days,start_on) values (f,'md1','k1','دواء','حسب الوصفة',1,5,current_date),(f,'md2','k1','قديم','حسب الوصفة',1,5,current_date-30);
  perform pg_temp.t(own,'أمر دواء من وصفة شغالة','ok',format($q$insert into public.chat_messages(farm_id,id,peer,kind,code,camel_id,med_ref) values (%L,'d2',%L,'cmd','med','k1','m:md1')$q$,f,wa));
  perform pg_temp.t(own,'وصفة مطية ثانية تنرفض','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,code,camel_id,med_ref) values (%L,'d3',%L,'cmd','med','k2','m:md1')$q$,f,wa));
  perform pg_temp.t(own,'وصفة خلصت تنرفض','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,code,camel_id,med_ref) values (%L,'d4',%L,'cmd','med','k1','m:md2')$q$,f,wa));

  -- أصوات الأوامر
  perform pg_temp.t(own,'المالك يسجل صوت الأمر','ok',format($q$insert into public.chat_phrases(farm_id,id,data) values (%L,'ur|wash',%L)$q$,f,au));
  perform pg_temp.t(wa,'العامل يسمعه','1','select 1 from public.chat_phrases');
  perform pg_temp.t(wa,'العامل ما يغيره','no',$q$update public.chat_phrases set data='data:audio/mp4;base64,BBBB'$q$);
  perform pg_temp.t(str,'الغريب ما يسمعه','0','select 1 from public.chat_phrases');

  -- الملاحظات
  perform pg_temp.t(own,'المالك يكتب ملاحظة','ok',format($q$insert into public.farm_notes(farm_id,id,body,camel_id) values (%L,'n1','زينة اليوم','k1')$q$,f));
  perform pg_temp.t(trn,'المضمر يكتب ملاحظة','ok',format($q$insert into public.farm_notes(farm_id,id,body) values (%L,'n2','ملاحظة')$q$,f));
  perform pg_temp.t(wa,'العامل ما يشوف الملاحظات','0','select 1 from public.farm_notes');
  perform pg_temp.t(wa,'ولا يكتبها','no',format($q$insert into public.farm_notes(farm_id,id,body) values (%L,'n3','x')$q$,f));
  perform pg_temp.t(trn,'المضمر ما يعدل ملاحظة المالك','no',$q$update public.farm_notes set body='x' where id='n1'$q$);
  perform pg_temp.t(trn,'ولا يحذفها','no',$q$delete from public.farm_notes where id='n1'$q$);
  perform pg_temp.t(own,'المالك يحذف أي ملاحظة','ok',$q$delete from public.farm_notes where id='n2'$q$);
  perform pg_temp.t(own,'ملاحظة بملف من الشات تنرفض','no',format($q$insert into public.farm_notes(farm_id,id,file_id) values (%L,'n4','f3')$q$,f));
  perform pg_temp.t(own,'صوت ملاحظة','ok',format($q$insert into public.chat_files(farm_id,id,scope,data) values (%L,'nf','note',%L)$q$,f,au));
  perform pg_temp.t(own,'ملاحظة صوتية','ok',format($q$insert into public.farm_notes(farm_id,id,file_id) values (%L,'n5','nf')$q$,f));
  perform pg_temp.t(wa,'العامل ما يسمع صوت الملاحظة','0',$q$select 1 from public.chat_files where id='nf'$q$);
  perform pg_temp.t(own,'حذفها','ok',$q$delete from public.farm_notes where id='n5'$q$); select count(*) into v_n from public.chat_files where id='nf'; perform pg_temp.c('يمسح صوتها', v_n=0);
  select count(*) into v_n from public.audit_logs where table_name='farm_notes'; perform pg_temp.c('الملاحظات مسجلة في سجل العمليات', v_n=5, v_n::text);

  -- إلغاء العضوية، وحذف المطية، وتخصيص المضمر
  perform pg_temp.t(own,'المالك يفتح محادثة العمال للمضمر','ok',format($q$select public.set_role_permission(%L,'trainer','chat.workers',true)$q$,f));
  perform pg_temp.t(trn,'فيرسل للعامل','ok',format($q$insert into public.chat_messages(farm_id,id,peer,kind,body) values (%L,'m6',%L,'text','x')$q$,f,wa));
  select count(*) into v_n from public.chat_messages where channel='vet'; perform pg_temp.t(trn,'وما يشوف محادثة البيطري','0',$q$select 1 from public.chat_messages where channel='vet'$q$);
  delete from public.medications where farm_id=f; delete from public.camels where id='k1' and farm_id=f; select count(*) into v_n from public.chat_messages where id in ('m1','m2') and camel_id is null; perform pg_temp.c('حذف المطية يخلي الرسائل', v_n=2, v_n::text);
  perform pg_temp.t(own,'إلغاء عضوية العامل','ok',format($q$select public.remove_member(%L,%L)$q$,f,wa));
  perform pg_temp.t(wa,'بعدها ما يشوف شي','0','select 1 from public.chat_messages');
  perform pg_temp.t(wa,'ولا يرسل','no',format($q$insert into public.chat_messages(farm_id,id,peer,kind,body) values (%L,'x10',%L,'text','x')$q$,f,wa));
  perform pg_temp.t(own,'والمالك يشوف القديم','ok',format($q$select 1 from public.chat_messages where peer=%L$q$,wa));
end $$;
select count(*) filter (where ok) as passed, count(*) filter (where not ok) as failed, coalesce(jsonb_agg(jsonb_build_object('test',test,'got',got) order by n) filter (where not ok),'[]') as failures from r;
rollback;
