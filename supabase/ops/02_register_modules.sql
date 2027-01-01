-- ترحيل modules انشغل من محرر SQL، فما انكتب في سجل الترحيلات. هذا يكتبه بس، وما يغير أي جدول.
-- نفس مفعول: supabase migration repair --status applied 20270101145300
insert into supabase_migrations.schema_migrations(version, name)
select '20270101145300', 'modules'
where to_regclass('public.training_sessions') is not null
  and not exists (select 1 from supabase_migrations.schema_migrations where name = 'modules' or version = '20270101145300');
