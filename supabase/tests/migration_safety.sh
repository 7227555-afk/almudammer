#!/bin/bash
# سلامة ترحيل التصحيح: فشل في النص، إعادة التشغيل، بيانات قديمة، بيانات تمنع التشغيل. قواعد اختبار بس.
H=$(cd "$(dirname "$0")/.." && pwd); M=$(ls "$H"/migrations/*_audit_hardening.sql); ok=0; bad=0
t(){ if [ "$2" = "$3" ]; then ok=$((ok+1)); echo "نجح  $1"; else bad=$((bad+1)); echo "فشل  $1  <-- $2 / $3"; fi; }
new(){ psql -q -d postgres -c "drop database if exists $1 with (force)" -c "create database $1" 2>/dev/null; psql -q -d $1 -v ON_ERROR_STOP=1 -f "$H/tests/local_supabase_stub.sql" 2>/dev/null; for f in "$H"/migrations/*.sql; do [ "$f" = "$M" ] || psql -q -1 -d $1 -v ON_ERROR_STOP=1 -f "$f"; done; }
fp(){ psql -d $1 -At -f "$H/tests/fingerprint.sql" | md5sum; }
run(){ psql -q -1 -d $1 -v ON_ERROR_STOP=1 -f "$2" 2>&1 | grep -v NOTICE | grep -o 'ERROR.*' | head -1; }
new t_mig; before=$(fp t_mig)
L=$(wc -l < "$M"); fails=0; steps=0
# نقطع الملف بعد كل أمر ونزرع خطأ، ونتأكد إن القاعدة رجعت مثل ما كانت
python3 - "$M" > /tmp/mig_cuts.txt <<'PY'
import sys,re
s=open(sys.argv[1]).read(); d=False; i=0; out=[]
while i<len(s):
    if s.startswith('$$',i): d=not d; i+=2; continue
    if not d and s.startswith('--',i): i=s.index('\n',i); continue
    if not d and s[i]==';': out.append(len(s[:i+1].encode()))
    i+=1
print(*out)
PY
for c in $(cat /tmp/mig_cuts.txt); do steps=$((steps+1)); head -c $c "$M" > /tmp/mig_cut.sql; printf "\n select 1/0;\n" >> /tmp/mig_cut.sql; run t_mig /tmp/mig_cut.sql ; done >/dev/null
t "فشل بعد أي أمر من $steps يرجع القاعدة مثل ما كانت" "$(fp t_mig)" "$before"
t "التشغيل الأول ينجح" "$(run t_mig "$M")" ""; after=$(fp t_mig)
case "$(run t_mig "$M")" in *'مطبق من قبل'*) x=1;; *) x=0;; esac; t "التشغيل الثاني يرفض من أوله" $x 1; t "وما يغير شي" "$(fp t_mig)" "$after"
# قاعدة فيها بيانات من النسخة المنشورة
new t_old; psql -q -d t_old -v ON_ERROR_STOP=1 <<'SQL'
insert into auth.users(id,email) values ('00000000-0000-0000-0000-000000000001','a@test.invalid');
insert into farms(id,name,owner_id) values ('00000000-0000-0000-0000-00000000000f','ق','00000000-0000-0000-0000-000000000001'); \set f '''00000000-0000-0000-0000-00000000000f'''
insert into farm_members(farm_id,user_id,role_id) values (:f,'00000000-0000-0000-0000-000000000001','owner');
insert into camels(farm_id,id,name) values (:f,'k1','x'),(:f,'k2','y'); insert into workers(farm_id,id,name) values (:f,'w1','أنور'); insert into worker_files(farm_id,id,salary,job) values (:f,'w1',1500,'عامل');
insert into training_programs(farm_id,id,name,start_on,camel_ids) values (:f,'p1','x','2027-01-01','["k1","راح"]'); insert into training_sessions(farm_id,id,camel_id,done_on,type,program_id) values (:f,'s1','k1','2027-01-01','x','p1'),(:f,'s2','k1','2027-01-01','x','');
insert into inventory_items(farm_id,id,name,quantity) values (:f,'i1','شعير',5); insert into inventory_moves(farm_id,id,item_id,moved_on,kind,qty) values (:f,'v1','i1','2027-01-01','out',4);
insert into expenses(farm_id,id,spent_on,amount,worker_id) values (:f,'e1','2027-01-01',1500,'w1'); insert into races(farm_id,id,camel_id,race_date,prize) values (:f,'r1','k1','2027-01-01',5000);
set session_replication_role = replica; insert into health_reports(farm_id,id,camel_id,kind,report_date,status) values (:f,'h1','k1','full','2027-01-01','approved'); insert into treatments(farm_id,id,camel_id,approved_on,name,dose,times,days) values (:f,'h1','k1','2027-01-01','x','x',1,1);
SQL
cnt="select count(*)||'/'||(select count(*) from training_sessions)||'/'||(select count(*) from expenses)||'/'||(select count(*) from inventory_moves)||'/'||(select count(*) from health_reports)||'/'||(select count(*) from treatments)||'/'||(select sum(prize) from races)||'/'||(select count(*) from worker_files) from camels"
b=$(psql -d t_old -Atc "$cnt"); t "الترحيل ينجح وفي بيانات قديمة" "$(run t_old "$M")" ""; t "ولا سجل ضاع" "$(psql -d t_old -Atc "$cnt")" "$b"
t "الراتب انتقل لجدول الرواتب" "$(psql -d t_old -Atc "select p.salary||'/'||f.salary from worker_pay p join worker_files f using (farm_id,id)")" "1500.00/0.00"
t "ربط الجلسات سليم" "$(psql -d t_old -Atc "select string_agg(id||'='||coalesce(program_id,'فاضي'),',' order by id) from training_sessions")" "s1=p1,s2=فاضي"
t "المطية اللي مب موجودة انشالت من البرنامج" "$(psql -d t_old -Atc "select camel_ids from training_programs")" '["k1"]'
psql -q -d t_old -c "update worker_files set salary=1700 where id='w1'"; t "التطبيق القديم يكتب الراتب فيوصل للمكان الصح" "$(psql -d t_old -Atc "select p.salary||'/'||f.salary from worker_pay p join worker_files f using (farm_id,id)")" "1700.00/0.00"
psql -q -d t_old -c "delete from training_programs"; t "حذف البرنامج يخلي الجلسات" "$(psql -d t_old -Atc "select count(*)||'/'||count(program_id) from training_sessions")" "2/0"
psql -q -d t_old -c "insert into training_programs(farm_id,id,name,start_on,camel_ids) select id,'p2','x','2027-01-01','[\"k1\",\"k2\"]' from farms" -c "delete from camels where id='k1'"; t "حذف المطية يشيلها من البرامج" "$(psql -d t_old -Atc "select camel_ids from training_programs")" '["k2"]'
t "حذف عزبة كاملة ما يتعطل" "$(psql -q -d t_old -c 'delete from farms' 2>&1)" ""
# بيانات غلط تمنع الترحيل برسالة واضحة
new t_neg; psql -q -d t_neg -c "insert into auth.users(id,email) values ('00000000-0000-0000-0000-000000000001','a')" -c "insert into farms(id,name,owner_id) values ('00000000-0000-0000-0000-00000000000f','ق','00000000-0000-0000-0000-000000000001')" -c "insert into inventory_items(farm_id,id,name,quantity) select id,'i','x',1 from farms" -c "insert into inventory_moves(farm_id,id,item_id,moved_on,kind,qty) select id,'v','i','2027-01-01','out',5 from farms"
case "$(run t_neg "$M")" in *'رصيده سالب'*) x=1;; *) x=0;; esac; t "رصيد سالب قديم يوقف الترحيل برسالة" $x 1
t "ملف الفحص المسبق يكشفه" "$(psql -d t_neg -At -f "$H/ops/01_preflight.sql" | grep -c '|f|')" 1
new t_pre; t "ملف الفحص المسبق سليم على نسخة الإنتاج" "$(psql -d t_pre -At -f "$H/ops/01_preflight.sql" | grep -c '|f|')" 0
# قفل: لو جدول مشغول، الترحيل يوقف بعد 5 ثواني بدل ما يعلق التطبيق
( psql -q -d t_pre -c "begin; lock table public.permissions in share mode; select pg_sleep(8); commit;" >/dev/null ) & sleep 1; case "$(run t_pre "$M")" in *'lock timeout'*) x=1;; *) x=0;; esac; t "جدول مشغول: يوقف بأمان" $x 1; wait
echo; echo "نجح $ok، فشل $bad"; for d in t_mig t_old t_neg t_pre; do psql -q -d postgres -c "drop database if exists $d with (force)"; done; [ $bad = 0 ]
