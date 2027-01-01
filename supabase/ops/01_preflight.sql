-- قراءة بس. شغّله قبل ترحيل التصحيح. كل سطر لازم يكون ok = true
select * from (
  select 1 n, 'إصدار Postgres 15 أو أحدث' as chk, current_setting('server_version_num')::int >= 150000 as ok, current_setting('server_version') as got
  union all select 2, 'ترحيل modules موجود', to_regclass('public.training_sessions') is not null, coalesce(to_regclass('public.training_sessions')::text,'ناقص')
  union all select 3, 'ترحيل التصحيح ما انطبق من قبل', to_regclass('public.worker_pay') is null, coalesce(to_regclass('public.worker_pay')::text,'ما انطبق')
  union all select 4, 'ما في رصيد مخزون سالب', count(*) = 0, count(*)::text from public.inventory_items i where i.quantity + coalesce((select sum(case m.kind when 'in' then m.qty else -m.qty end) from public.inventory_moves m where m.farm_id = i.farm_id and m.item_id = i.id), 0) < 0
  union all select 5, 'ما في جلسة ببرنامج مب موجود في عزبتها', count(*) = 0, count(*)::text from public.training_sessions s where s.program_id <> '' and not exists (select 1 from public.training_programs p where p.farm_id = s.farm_id and p.id = s.program_id)
  union all select 6, 'ما في راحة قبل التمرين', count(*) = 0, count(*)::text from public.training_sessions where rest_until < done_on
  union all select 7, 'ما في فترة سحب قبل بداية العلاج', count(*) = 0, count(*)::text from (select 1 from public.medications where withdraw_until < start_on union all select 1 from public.treatments where withdraw_until < approved_on) x
  union all select 8, 'كل الجداول عليها RLS', count(*) = 0, count(*)::text from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity
) q order by n;
