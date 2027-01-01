-- المضمّر: تصحيح المرحلة الثانية بعد المراجعة الأمنية.
-- لازم يشتغل في معاملة وحدة (apply_migration أو supabase db push أو محرر SQL دفعة وحدة). أي خطأ يتراجع عن الكل.
-- إعادة تشغيله ترفض من أول سطر بدون ما تغير شي.
set lock_timeout = '5s';

do $$ begin
  if current_setting('server_version_num')::int < 150000 then raise exception 'preflight: يحتاج Postgres 15 أو أحدث'; end if;
  if to_regclass('public.training_sessions') is null then raise exception 'preflight: ترحيل modules ناقص'; end if;
  if to_regclass('public.worker_pay') is not null then raise exception 'preflight: هذا الترحيل مطبق من قبل'; end if;
  if exists (select 1 from public.inventory_items i where i.quantity + coalesce((select sum(case m.kind when 'in' then m.qty else -m.qty end) from public.inventory_moves m where m.farm_id = i.farm_id and m.item_id = i.id), 0) < 0) then raise exception 'preflight: في صنف رصيده سالب، صححه أول'; end if;
  if exists (select 1 from public.training_sessions s where s.program_id <> '' and not exists (select 1 from public.training_programs p where p.farm_id = s.farm_id and p.id = s.program_id)) then raise exception 'preflight: في جلسة مربوطة ببرنامج مب موجود في عزبتها'; end if;
end $$;

-- ============ 1. الصلاحيات ============
-- requires: الصلاحية ما تشتغل إلا مع اللي تعتمد عليها (ما في كتابة بدون مشاهدة)
alter table public.permissions add column requires text references public.permissions(id);
create index permissions_requires_idx on public.permissions(requires);
insert into public.permissions(id, name_ar) values ('payroll.read', 'مشاهدة الرواتب'), ('payroll.write', 'تعديل الرواتب');
update public.permissions set name_ar = 'ملفات العمال والحضور' where id = 'staff.manage';
update public.permissions p set requires = v.r from (values ('health.write','health.read'),('treatments.approve','health.read'),('finance.write','finance.read'),('inventory.write','inventory.read'),('payroll.write','payroll.read'),('camels.delete','camels.write')) v(p, r) where p.id = v.p;
insert into public.role_permissions(role_id, permission_id) select r, p from unnest(array['owner','manager']) r, unnest(array['payroll.read','payroll.write']) p;

-- هل الدور عنده الصلاحية في هالعزبة؟ الأساسية والمالك ما يتأثرون بالتخصيص
create function app.role_has(f uuid, r text, p text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare pm public.permissions; a boolean;
begin
  select * into pm from public.permissions x where x.id = p;
  if pm.id is null then return false; end if;
  a := exists (select 1 from public.role_permissions x where x.role_id = r and x.permission_id = p);
  if pm.customizable and r <> 'owner' then
    a := coalesce((select o.allowed from public.farm_role_overrides o where o.farm_id = f and o.role_id = r and o.permission_id = p), a);
  end if;
  return a and (pm.requires is null or app.role_has(f, r, pm.requires));
end $$;
create or replace function app.farms_with(p text) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select m.farm_id from public.farm_members m
  where m.user_id = (select auth.uid()) and m.status = 'active' and app.role_has(m.farm_id, m.role_id, p)
$$;

create function app.put_role_permission(f uuid, r text, p text, a boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if a = exists (select 1 from public.role_permissions where role_id = r and permission_id = p) then
    delete from public.farm_role_overrides where farm_id = f and id = r || '|' || p;
  else
    insert into public.farm_role_overrides(farm_id, id, role_id, permission_id, allowed) values (f, r || '|' || p, r, p, a)
      on conflict (farm_id, id) do update set allowed = excluded.allowed where public.farm_role_overrides.allowed is distinct from excluded.allowed;
  end if;
end $$;
-- فتح الكتابة يفتح المشاهدة، وإغلاق المشاهدة يغلق الكتابة
create or replace function public.set_role_permission(p_farm uuid, p_role text, p_permission text, p_allowed boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare x text;
begin
  perform app.need(p_farm, 'members.manage');
  if p_allowed is null then raise exception 'bad_value'; end if;
  if not exists (select 1 from public.roles where id = p_role and id <> 'owner') then raise exception 'bad_role'; end if;
  if not exists (select 1 from public.permissions where id = p_permission and customizable) then raise exception 'fixed_permission' using errcode = '42501'; end if;
  perform app.put_role_permission(p_farm, p_role, p_permission, p_allowed);
  for x in select q.id from public.permissions q join public.permissions me on me.id = p_permission
           where q.customizable and ((p_allowed and q.id = me.requires) or (not p_allowed and q.requires = me.id)) loop
    perform app.put_role_permission(p_farm, p_role, x, p_allowed);
  end loop;
end $$;

-- ============ 2. الرواتب منفصلة عن إدارة العمال ============
create table public.worker_pay (
  farm_id uuid not null, id text not null, salary numeric(12,2) not null default 0 check (salary >= 0),
  created_at timestamptz not null default now(), created_by uuid, updated_at timestamptz not null default now(), updated_by uuid,
  primary key (farm_id, id), constraint worker_pay_fk foreign key (farm_id, id) references public.workers(farm_id, id) on delete cascade
);
insert into public.worker_pay(farm_id, id, salary) select farm_id, id, salary from public.worker_files where salary > 0;
create trigger stamp before insert or update on public.worker_pay for each row execute function app.stamp();
create trigger audit after insert or update or delete on public.worker_pay for each row execute function app.write_audit();
alter table public.worker_pay enable row level security;
revoke all on public.worker_pay from anon, authenticated;
grant select, insert, update, delete on public.worker_pay to authenticated;
create policy worker_pay_read on public.worker_pay for select to authenticated using (farm_id in (select app.farms_with('payroll.read')));
create policy worker_pay_add on public.worker_pay for insert to authenticated with check (farm_id in (select app.farms_with('payroll.write')));
create policy worker_pay_edit on public.worker_pay for update to authenticated using (farm_id in (select app.farms_with('payroll.write'))) with check (farm_id in (select app.farms_with('payroll.write')));
create policy worker_pay_remove on public.worker_pay for delete to authenticated using (farm_id in (select app.farms_with('payroll.write')));
-- worker_files.salary عمود قديم: يتم صفر، واللي يكتبه تطبيق ما تحدث ينتقل لـworker_pay. ينحذف العمود في ترحيل لاحق
create function app.route_salary() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.salary > 0 then
    if (select auth.uid()) is not null and not app.can(new.farm_id, 'payroll.write') then raise exception 'not_allowed' using errcode = '42501'; end if;
    insert into public.worker_pay(farm_id, id, salary) values (new.farm_id, new.id, new.salary) on conflict (farm_id, id) do update set salary = excluded.salary;
    new.salary := 0;
  end if;
  return new;
end $$;
update public.worker_files set salary = 0 where salary > 0;
create trigger route_salary before insert or update of salary on public.worker_files for each row execute function app.route_salary();
comment on column public.worker_files.salary is 'قديم: استخدم worker_pay';
-- الراتب المدفوع سطر في المصاريف فيه worker_id: يحتاج صلاحية الرواتب بعد
drop policy expenses_read on public.expenses; drop policy expenses_add on public.expenses; drop policy expenses_edit on public.expenses; drop policy expenses_remove on public.expenses;
create policy expenses_read on public.expenses for select to authenticated using (farm_id in (select app.farms_with('finance.read')) and (worker_id = '' or farm_id in (select app.farms_with('payroll.read'))));
create policy expenses_add on public.expenses for insert to authenticated with check (farm_id in (select app.farms_with('finance.write')) and (worker_id = '' or farm_id in (select app.farms_with('payroll.write'))));
create policy expenses_edit on public.expenses for update to authenticated using (farm_id in (select app.farms_with('finance.write')) and (worker_id = '' or farm_id in (select app.farms_with('payroll.write')))) with check (farm_id in (select app.farms_with('finance.write')) and (worker_id = '' or farm_id in (select app.farms_with('payroll.write'))));
create policy expenses_remove on public.expenses for delete to authenticated using (farm_id in (select app.farms_with('finance.write')) and (worker_id = '' or farm_id in (select app.farms_with('payroll.write'))));
-- العامل اللي يطلع من العزبة ينأرشف، فيتم حضوره ورواتبه
alter table public.workers add column active boolean not null default true;
-- حذف العامل كان يمسح راتبه وحضوره، حتى لو اللي حذف ما يشوفهم. العامل اللي عليه سجل ينأرشف، والأرشفة لمن يدير العمال
create function app.guard_worker() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is null then return coalesce(new, old); end if;
  if tg_op = 'UPDATE' then
    if not app.can(new.farm_id, 'staff.manage') then raise exception 'archive_needs_staff_manage' using errcode = '42501'; end if;
    return new;
  end if;
  if exists (select 1 from public.worker_files x where x.farm_id = old.farm_id and x.id = old.id)
    or exists (select 1 from public.worker_pay x where x.farm_id = old.farm_id and x.id = old.id)
    or exists (select 1 from public.attendance x where x.farm_id = old.farm_id and x.worker_id = old.id)
    or exists (select 1 from public.expenses x where x.farm_id = old.farm_id and x.worker_id = old.id)
    or exists (select 1 from public.medication_logs x where x.farm_id = old.farm_id and x.worker_id = old.id) then raise exception 'worker_has_records' using errcode = '23503'; end if;
  return old;
end $$;
create trigger guard_worker_del before delete on public.workers for each row execute function app.guard_worker();
create trigger guard_worker_active before update of active on public.workers for each row when (new.active is distinct from old.active) execute function app.guard_worker();

-- ============ 3. سجل العمليات ما يكشف اللي ما تقدر تشوفه ============
create table app.audit_scopes (table_name text primary key, permission_id text not null references public.permissions(id));
create index audit_scopes_permission_idx on app.audit_scopes(permission_id);
revoke all on app.audit_scopes from public, anon, authenticated;
insert into app.audit_scopes(table_name, permission_id)
  select t, 'data.read' from unnest(array['farms','camels','photos','camel_weights','camel_measures','races','treatments','treatment_logs','treatment_assignments','medications','medication_logs','workers','tasks','task_logs','week_schedules','feeding_plans','feeding_logs','farm_settings','training_programs','training_sessions']) t
  union all select t, 'health.read' from unnest(array['camel_notes','health_reports','medical_records']) t
  union all select t, 'members.read' from unnest(array['farm_members','farm_role_overrides']) t
  union all select t, 'members.manage' from unnest(array['farm_invitations','ownership_transfers']) t
  union all select t, 'staff.manage' from unnest(array['worker_files','attendance']) t
  union all select t, 'inventory.read' from unnest(array['inventory_items','inventory_moves']) t
  union all values ('subscriptions','subscription.read'), ('expenses','finance.read'), ('worker_pay','payroll.read');
-- جدول ما انكتب له نطاق ما يطلع لأحد، فالنسيان ما يكشف شي
create function app.audit_visible() returns table(farm_id uuid, table_name text)
language sql stable security definer set search_path = '' as $$
  select m.farm_id, s.table_name from public.farm_members m cross join app.audit_scopes s
  where m.user_id = (select auth.uid()) and m.status = 'active' and app.role_has(m.farm_id, m.role_id, 'audit.read') and app.role_has(m.farm_id, m.role_id, s.permission_id)
$$;
create function app.audit_has_pay(t text, o jsonb, n jsonb) returns boolean
language sql immutable set search_path = '' as $$
  select case t when 'expenses' then coalesce(n->>'worker_id','') <> '' or coalesce(o->>'worker_id','') <> ''
                when 'worker_files' then coalesce((n->>'salary')::numeric,0) > 0 or coalesce((o->>'salary')::numeric,0) > 0 else false end
$$;
drop policy audit_read on public.audit_logs;
create policy audit_read on public.audit_logs for select to authenticated using (
  (farm_id, table_name) in (select v.farm_id, v.table_name from app.audit_visible() v)
  and (not app.audit_has_pay(table_name, old_data, new_data) or farm_id in (select app.farms_with('payroll.read'))));

-- ============ 4. العلاقات ============
-- الجلسة والبرنامج من نفس العزبة. حذف البرنامج يفك الربط ويخلي الجلسة
alter table public.training_sessions alter column program_id drop not null, alter column program_id drop default;
update public.training_sessions set program_id = null where program_id = '';
create function app.blank_program() returns trigger language plpgsql set search_path = '' as $$ begin new.program_id := nullif(new.program_id, ''); return new; end $$;
create trigger normalize before insert or update of program_id on public.training_sessions for each row execute function app.blank_program();
alter table public.training_sessions
  add constraint training_sessions_program_fk foreign key (farm_id, program_id) references public.training_programs(farm_id, id) on delete set null (program_id),
  add constraint training_sessions_rest check (rest_until is null or rest_until >= done_on);
create index training_sessions_program_idx on public.training_sessions(farm_id, program_id);

-- قائمة مطايا البرنامج: مطايا هالعزبة بس، بدون تكرار
create function app.own_camels() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if jsonb_typeof(new.camel_ids) = 'array' then
    select coalesce(jsonb_agg(x.id order by x.o), '[]') into new.camel_ids
      from (select c.id, min(a.o) o from jsonb_array_elements(new.camel_ids) with ordinality a(v, o) join public.camels c on c.farm_id = new.farm_id and jsonb_typeof(a.v) = 'string' and c.id = a.v #>> '{}' group by c.id) x;
  end if;
  return new;
end $$;
create trigger own_camels before insert or update of camel_ids on public.training_programs for each row execute function app.own_camels();
update public.training_programs set camel_ids = camel_ids;
create function app.forget_camel() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.training_programs set camel_ids = camel_ids - old.id where farm_id = old.farm_id and camel_ids ? old.id;
  return null;
end $$;
create trigger forget_camel after delete on public.camels for each row execute function app.forget_camel();

-- اسم العامل في السجل لازم يكون من العزبة وقت الكتابة. بدون مفتاح أجنبي، عشان السجل يبقى لو انحذف العامل
create function app.check_worker() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.worker_id <> '' and (tg_op = 'INSERT' or new.worker_id is distinct from old.worker_id)
     and not exists (select 1 from public.workers w where w.farm_id = new.farm_id and w.id = new.worker_id) then raise exception 'unknown_worker' using errcode = '23503'; end if;
  return new;
end $$;
create trigger check_worker before insert or update of worker_id on public.expenses for each row execute function app.check_worker();
create trigger check_worker before insert or update of worker_id on public.medication_logs for each row execute function app.check_worker();

-- مبلغ الجائزة رقم مالي
create function app.guard_prize() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.prize is distinct from (case when tg_op = 'UPDATE' then old.prize else 0 end) and not app.can(new.farm_id, 'finance.write') then raise exception 'not_allowed' using errcode = '42501'; end if;
  return new;
end $$;
create trigger guard_prize before insert or update of prize on public.races for each row execute function app.guard_prize();

-- ============ 5. الطب ============
create or replace function app.guard_report() returns trigger
language plpgsql set search_path = '' as $$
begin
  if app.can(new.farm_id, 'treatments.approve') then return new; end if;
  if tg_op = 'INSERT' then
    if new.status in ('approved','clear') or new.decided_on is not null then raise exception 'vet_only' using errcode = '42501'; end if;
  elsif old.status in ('approved','clear') then
    -- الفحص اللي قرر فيه البيطري مقفول بالكامل
    if (new.status, new.decided_on, new.vals, new.camel_id, new.vet_ref, new.kind, new.report_date, new.fecal, new.photo_id)
       is distinct from (old.status, old.decided_on, old.vals, old.camel_id, old.vet_ref, old.kind, old.report_date, old.fecal, old.photo_id) then raise exception 'vet_only' using errcode = '42501'; end if;
  elsif new.status in ('approved','clear') or new.decided_on is distinct from old.decided_on then raise exception 'vet_only' using errcode = '42501';
  end if;
  return new;
end $$;
drop policy health_reports_remove on public.health_reports;
create policy health_reports_remove on public.health_reports for delete to authenticated using (
  farm_id in (select app.farms_with('treatments.approve')) or (farm_id in (select app.farms_with('camels.delete')) and status not in ('approved','clear')));

-- الحساسية: أي عضو صحي يضيفها، والبيطري بس يقفلها أو يحذفها. صاحبها يصححها خلال يوم
create function app.medical_locked(k text, by_user uuid, made timestamptz) returns boolean
language sql stable set search_path = '' as $$ select app.vet_kind(k) or (k = 'allergy' and (by_user is distinct from (select auth.uid()) or made < now() - interval '1 day')) $$;
create or replace function app.guard_medical() returns trigger
language plpgsql set search_path = '' as $$
begin
  if not app.can(new.farm_id, 'treatments.approve') and (app.vet_kind(new.kind) or (tg_op = 'UPDATE' and app.medical_locked(old.kind, old.created_by, old.created_at))) then raise exception 'vet_only' using errcode = '42501'; end if;
  if (new.kind = 'clearance') <> (new.status in ('fit','unfit')) then raise exception 'bad_status' using errcode = '23514'; end if;
  return new;
end $$;
drop policy medical_records_remove on public.medical_records;
create policy medical_records_remove on public.medical_records for delete to authenticated using (
  farm_id in (select app.farms_with('treatments.approve')) or (farm_id in (select app.farms_with('health.write')) and not app.medical_locked(kind, created_by, created_at)));

alter table public.medications add constraint medications_withdraw_after check (withdraw_until is null or withdraw_until >= start_on);
alter table public.treatments add constraint treatments_withdraw_after check (withdraw_until is null or withdraw_until >= approved_on);
-- إعطاء الدواء: مب قبل بدايته، ولا بتاريخ ياي (يوم سماح لفرق التوقيت)
create function app.check_dose_date() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.log_date > current_date + 1 or exists (select 1 from public.medications m where m.farm_id = new.farm_id and m.id = new.medication_id and new.log_date < m.start_on) then raise exception 'bad_date' using errcode = '23514'; end if;
  return new;
end $$;
create trigger check_dose_date before insert or update of log_date, medication_id on public.medication_logs for each row execute function app.check_dose_date();

-- صور التحاليل والأشعة بيانات طبية
create index health_reports_photo_idx on public.health_reports(farm_id, photo_id) where photo_id <> '';
create index medical_records_photos_idx on public.medical_records using gin (photo_ids);
create function app.medical_photo(f uuid, p text, decided boolean) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.health_reports h where h.farm_id = f and h.photo_id = p and p <> '' and (not decided or h.status in ('approved','clear')))
      or exists (select 1 from public.medical_records m where m.farm_id = f and m.photo_ids ? p and (not decided or app.vet_kind(m.kind)))
$$;
drop policy photos_read on public.photos;
create policy photos_read on public.photos for select to authenticated using (
  farm_id in (select app.farms_with('health.read')) or (farm_id in (select app.farms_with('data.read')) and not app.medical_photo(farm_id, id, false)));
drop policy photos_remove on public.photos;
create policy photos_remove on public.photos for delete to authenticated using (
  farm_id in (select app.farms_with('camels.write')) and (farm_id in (select app.farms_with('treatments.approve')) or not app.medical_photo(farm_id, id, true)));

-- ============ 6. المخزون ============
-- الرصيد = الافتتاحي + الداخل - الطالع. القاعدة تقفل الصنف قبل أي حركة، فالأجهزة تمشي ورا بعض وما يصير سالب
alter table public.inventory_items add column archived boolean not null default false;
create function app.item_balance(f uuid, i text) returns numeric
language sql volatile security definer set search_path = '' as $$
  select x.quantity + coalesce((select sum(case m.kind when 'in' then m.qty else -m.qty end) from public.inventory_moves m where m.farm_id = f and m.item_id = i), 0) from public.inventory_items x where x.farm_id = f and x.id = i
$$;
create function app.lock_item() returns trigger
language plpgsql security definer set search_path = '' as $$
declare p numeric; n public.inventory_moves := case when tg_op = 'DELETE' then old else new end; o text := case when tg_op = 'UPDATE' then old.item_id end;
begin
  if o is distinct from n.item_id and o is not null then
    perform 1 from public.inventory_items where farm_id = n.farm_id and id in (o, n.item_id) order by id for update;
  end if;
  select price into p from public.inventory_items where farm_id = n.farm_id and id = n.item_id for update;
  if tg_op = 'DELETE' then return old; end if;
  -- تكلفة الصرف تثبت بسعر وقته، فتغيير السعر بعدين ما يغير التقارير القديمة
  if new.kind = 'out' then
    if new.cost is null then new.cost := round(new.qty * coalesce(p, 0), 2);
    elsif tg_op = 'UPDATE' and old.kind = 'out' and new.qty <> old.qty and new.cost = old.cost then new.cost := round(old.cost / old.qty * new.qty, 2); end if;
  end if;
  return new;
end $$;
create trigger lock_item before insert or delete or update of item_id, kind, qty on public.inventory_moves for each row execute function app.lock_item();
create function app.check_balance() returns trigger
language plpgsql security definer set search_path = '' as $$
declare i text;
begin
  for i in select distinct x from unnest(array[case when tg_op <> 'INSERT' then old.item_id end, case when tg_op <> 'DELETE' then new.item_id end]) x where x is not null loop
    if app.item_balance(coalesce(new.farm_id, old.farm_id), i) < 0 then raise exception 'insufficient_stock' using errcode = '23514'; end if;
  end loop;
  return null;
end $$;
create trigger check_balance after insert or delete or update of item_id, kind, qty on public.inventory_moves for each row execute function app.check_balance();
create function app.check_opening() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if app.item_balance(new.farm_id, new.id) < 0 then raise exception 'insufficient_stock' using errcode = '23514'; end if;
  return null;
end $$;
create trigger check_opening after update of quantity on public.inventory_items for each row when (new.quantity < old.quantity) execute function app.check_opening();
-- سجل الحركات ما ينمسح: التصحيح بحركة عكسية، والحذف لخطأ اليوم بس. الصنف اللي عليه حركات ينأرشف
drop policy inventory_moves_remove on public.inventory_moves;
create policy inventory_moves_remove on public.inventory_moves for delete to authenticated using (farm_id in (select app.farms_with('inventory.write')) and created_at > now() - interval '1 day');
create function app.keep_used_item() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is not null and exists (select 1 from public.inventory_moves m where m.farm_id = old.farm_id and m.item_id = old.id) then raise exception 'item_has_moves' using errcode = '23503'; end if;
  return old;
end $$;
create trigger keep_used_item before delete on public.inventory_items for each row execute function app.keep_used_item();
-- الرصيد الحالي وتنبيهاته محسوبة في القاعدة. security_invoker: نفس صلاحيات اللي يسأل
create view public.inventory_balances with (security_invoker = true) as
  select i.farm_id, i.id, i.name, i.category, i.unit, b.balance, round(b.balance * i.price, 2) as value, i.expires_on,
    i.low_at is not null and b.balance <= i.low_at as is_low, coalesce(i.expires_on < current_date, false) as is_expired, coalesce(i.expires_on between current_date and current_date + 30, false) as expires_soon
  from public.inventory_items i cross join lateral (select i.quantity + coalesce(sum(case m.kind when 'in' then m.qty else -m.qty end), 0) as balance from public.inventory_moves m where m.farm_id = i.farm_id and m.item_id = i.id) b
  where not i.archived;
revoke all on public.inventory_balances from anon, authenticated;
grant select on public.inventory_balances to authenticated;

-- ============ 7. صلاحيات الدوال ============
revoke execute on all functions in schema app from public, anon, authenticated;
grant execute on function app.farms_with(text), app.my_farms(), app.teammates(), app.can(uuid, text), app.vet_kind(text), app.medical_locked(text, uuid, timestamptz), app.medical_photo(uuid, text, boolean), app.audit_visible(), app.audit_has_pay(text, jsonb, jsonb) to authenticated;

-- آخر فحص: لو في جدول عليه سجل وما انكتب له نطاق، أو جدول بدون RLS، يتراجع كل شي
do $$ declare x text; begin
  select string_agg(c.relname, ', ') into x from pg_trigger t join pg_class c on c.oid = t.tgrelid where t.tgname = 'audit' and not exists (select 1 from app.audit_scopes s where s.table_name = c.relname);
  if x is not null then raise exception 'postcheck: جداول بدون نطاق في السجل: %', x; end if;
  select string_agg(relname, ', ') into x from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity;
  if x is not null then raise exception 'postcheck: جداول بدون RLS: %', x; end if;
end $$;
reset lock_timeout;
