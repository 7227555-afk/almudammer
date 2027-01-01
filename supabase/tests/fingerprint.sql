-- بصمة المخطط: نفس الرقم محلياً وعلى Supabase يعني القاعدتين متطابقتين
with x(k, v) as (
  select 'col', c.relname||'.'||a.attname||' '||format_type(a.atttypid,a.atttypmod)||a.attnotnull||coalesce(pg_get_expr(d.adbin,d.adrelid),'') from pg_attribute a join pg_class c on c.oid=a.attrelid left join pg_attrdef d on d.adrelid=c.oid and d.adnum=a.attnum where c.relnamespace='public'::regnamespace and c.relkind='r' and a.attnum>0 and not a.attisdropped
  union all select 'con', conrelid::regclass||' '||conname||' '||pg_get_constraintdef(oid) from pg_constraint where connamespace='public'::regnamespace and contype<>'n'
  union all select 'idx', indexdef from pg_indexes where schemaname='public'
  union all select 'pol', tablename||policyname||cmd||roles::text||coalesce(qual,'')||coalesce(with_check,'') from pg_policies where schemaname='public'
  union all select 'rls', relname||relrowsecurity from pg_class where relnamespace='public'::regnamespace and relkind='r'
  union all select 'fn', p.oid::regprocedure||' '||md5(p.prosrc)||p.prosecdef::text||p.provolatile::text||coalesce(p.proconfig::text,'') from pg_proc p where pronamespace in ('public'::regnamespace,'app'::regnamespace)
  union all select 'trg', pg_get_triggerdef(t.oid) from pg_trigger t join pg_class c on c.oid=t.tgrelid where not tgisinternal and (c.relnamespace='public'::regnamespace or tgname='almudammer_on_signup')
  union all select 'grant', table_name||grantee||privilege_type from information_schema.role_table_grants where table_schema='public' and grantee in ('anon','authenticated')
  union all select 'fngrant', p.oid::regprocedure||r||has_function_privilege(r,p.oid,'execute') from pg_proc p, unnest(array['anon','authenticated']) r where pronamespace in ('public'::regnamespace,'app'::regnamespace)
  union all select 'perm', role_id||permission_id from public.role_permissions)
select k, count(*) n, md5(string_agg(v, E'\n' order by v collate "C")) h from x group by k order by k;
