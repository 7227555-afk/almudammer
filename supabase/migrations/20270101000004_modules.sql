-- المضمّر، المرحلة الثانية: التدريب والطب والعمال والمخزون والحسابات، ودور المضمّر، وصلاحيات تتخصص لكل عزبة

-- ============ الأدوار والصلاحيات ============
insert into public.roles(id, name_ar, invitable) values ('trainer', 'مضمّر', true);
alter table public.permissions add column customizable boolean not null default true;
insert into public.permissions(id, name_ar) values
  ('training.log', 'تسجيل التمارين'), ('staff.manage', 'ملفات العمال والحضور والرواتب'), ('inventory.read', 'مشاهدة المخزون'), ('inventory.write', 'إدارة المخزون');
update public.permissions set name_ar = 'مشاهدة الحسابات' where id = 'finance.read';
update public.permissions set name_ar = 'إدارة الحسابات' where id = 'finance.write';
-- قيود أساسية ما تتغير: المالك بس يدير الأعضاء والاشتراك والملكية، والبيطري بس يعتمد العلاج
update public.permissions set customizable = false where id in ('farm.update', 'members.manage', 'subscription.read', 'ownership.transfer', 'treatments.approve', 'data.read');
insert into public.role_permissions(role_id, permission_id)
  select r, p from unnest(array['owner','manager']) r, unnest(array['training.log','staff.manage','inventory.read','inventory.write']) p
  union all select 'trainer', p from unnest(array['data.read','training.write','training.log','feeding.write','daily.log','health.read','health.write','races.write','inventory.read']) p;

create table public.farm_role_overrides (
  farm_id uuid not null references public.farms(id) on delete cascade,
  id text not null,
  role_id text not null references public.roles(id) check (role_id <> 'owner'),
  permission_id text not null references public.permissions(id),
  allowed boolean not null,
  primary key (farm_id, id), check (id = role_id || '|' || permission_id)
);
create index farm_role_overrides_role_idx on public.farm_role_overrides(role_id);
create index farm_role_overrides_permission_idx on public.farm_role_overrides(permission_id);
alter table public.farm_role_overrides enable row level security;
revoke all on public.farm_role_overrides from anon, authenticated;
grant select on public.farm_role_overrides to authenticated;
create policy farm_role_overrides_read on public.farm_role_overrides for select to authenticated using (farm_id in (select app.my_farms()));
create trigger audit after insert or update or delete on public.farm_role_overrides for each row execute function app.write_audit();

create or replace function app.farms_with(p text) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select m.farm_id from public.farm_members m
  join public.permissions pm on pm.id = p
  left join public.role_permissions rp on rp.role_id = m.role_id and rp.permission_id = p
  left join public.farm_role_overrides o on o.farm_id = m.farm_id and o.role_id = m.role_id and o.permission_id = p and pm.customizable and m.role_id <> 'owner'
  where m.user_id = (select auth.uid()) and m.status = 'active' and coalesce(o.allowed, rp.role_id is not null)
$$;
create function public.my_permissions(p_farm uuid) returns setof text
language sql stable security definer set search_path = '' as $$
  select pm.id from public.permissions pm where app.can(p_farm, pm.id)
$$;
create function public.set_role_permission(p_farm uuid, p_role text, p_permission text, p_allowed boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform app.need(p_farm, 'members.manage');
  if not exists (select 1 from public.roles where id = p_role and id <> 'owner') then raise exception 'bad_role'; end if;
  if not exists (select 1 from public.permissions where id = p_permission and customizable) then raise exception 'fixed_permission' using errcode = '42501'; end if;
  if p_allowed = exists (select 1 from public.role_permissions where role_id = p_role and permission_id = p_permission) then
    delete from public.farm_role_overrides where farm_id = p_farm and id = p_role || '|' || p_permission;
  else
    insert into public.farm_role_overrides(farm_id, id, role_id, permission_id, allowed) values (p_farm, p_role || '|' || p_permission, p_role, p_permission, p_allowed)
      on conflict (farm_id, id) do update set allowed = excluded.allowed;
  end if;
end $$;

-- ============ إضافات على الجداول الموجودة ============
alter table public.camels add column tag text not null default '', add column owner_name text not null default '', add column level text not null default '';
alter table public.races add column season text not null default '', add column trainer text not null default '', add column prize numeric(12,2) not null default 0 check (prize >= 0), add column note text not null default '';
-- فترة السحب يكتبها البيطري، ومعاها مصدرها. التطبيق ما يحط رقم من عنده
alter table public.treatments add column route text not null default '', add column withdraw_until date, add column withdraw_source text not null default '',
  add constraint treatments_withdraw_source check (withdraw_until is null or btrim(withdraw_source) <> '');
alter table public.expenses add column kind text not null default 'expense' check (kind in ('expense','income')), add column party text not null default '', add column worker_id text not null default '';
-- quantity = الرصيد الافتتاحي. الرصيد الحالي = الافتتاحي + الداخل - الطالع، عشان تعديلات الأجهزة ما تمسح بعضها
alter table public.inventory_items add column category text not null default '', add column expires_on date, add column price numeric(12,2) not null default 0 check (price >= 0), add column note text not null default '',
  add constraint inventory_items_quantity check (quantity >= 0);
alter table public.farm_settings drop constraint farm_settings_id_check, add constraint farm_settings_id_check check (id in ('types','prep','prepDays','plan','foods','mt'));
do $$ declare x text; begin
  foreach x in array array['read','add','edit','remove'] loop execute format('drop policy inventory_items_%s on public.inventory_items', x); end loop;
  create policy inventory_items_read on public.inventory_items for select to authenticated using (farm_id in (select app.farms_with('inventory.read')));
  create policy inventory_items_add on public.inventory_items for insert to authenticated with check (farm_id in (select app.farms_with('inventory.write')));
  create policy inventory_items_edit on public.inventory_items for update to authenticated using (farm_id in (select app.farms_with('inventory.write'))) with check (farm_id in (select app.farms_with('inventory.write')));
  create policy inventory_items_remove on public.inventory_items for delete to authenticated using (farm_id in (select app.farms_with('inventory.write')));
end $$;

-- ============ جداول الأقسام ============
create table public.training_programs (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null, name text not null check (char_length(name) between 1 and 120),
  camel_ids jsonb not null default '[]' check (jsonb_typeof(camel_ids) = 'array'), age_class text not null default '', level text not null default '', start_on date not null, end_on date,
  days jsonb not null default '{}' check (jsonb_typeof(days) = 'object'), status text not null default 'active' check (status in ('active','done')), note text not null default '', check (end_on is null or end_on >= start_on)
);
create table public.training_sessions (
  farm_id uuid not null, id text not null, camel_id text not null, done_on date not null, type text not null check (char_length(type) between 1 and 80),
  km numeric check (km > 0 and km <= 100), seconds int check (seconds > 0 and seconds <= 36000), effort int check (effort between 1 and 5), performance int check (performance between 1 and 5),
  fatigue boolean not null default false, rest_until date, trainer text not null default '', program_id text not null default '', note text not null default ''
);
create table public.camel_measures (
  farm_id uuid not null, id text not null, camel_id text not null, measured_on date not null,
  height_cm numeric check (height_cm > 0 and height_cm < 400), girth_cm numeric check (girth_cm > 0 and girth_cm < 400), length_cm numeric check (length_cm > 0 and length_cm < 500), note text not null default ''
);
create table public.medical_records (
  farm_id uuid not null, id text not null, camel_id text not null, kind text not null check (kind in ('diagnosis','injury','surgery','allergy','imaging','clearance','other')),
  on_date date not null, title text not null check (char_length(title) between 1 and 200), body text not null default '' check (char_length(body) <= 5000),
  status text not null default 'open' check (status in ('open','closed','fit','unfit')), follow_on date, doctor text not null default '', photo_ids jsonb not null default '[]' check (jsonb_typeof(photo_ids) = 'array')
);
create table public.medications (
  farm_id uuid not null, id text not null, camel_id text not null, name text not null check (char_length(name) between 1 and 200), dose text not null check (char_length(dose) between 1 and 400), route text not null default '',
  times int not null check (times between 1 and 12), days int not null check (days between 1 and 365), start_on date not null, doctor text not null default '', note text not null default '',
  withdraw_until date, withdraw_source text not null default '', constraint medications_withdraw_source check (withdraw_until is null or btrim(withdraw_source) <> '')
);
create table public.medication_logs (
  farm_id uuid not null, id text not null, medication_id text not null, log_date date not null, at_time text not null default '', worker_id text not null default ''
);
create table public.worker_files (
  farm_id uuid not null, id text not null, phone text not null default '', job text not null default '', salary numeric(12,2) not null default 0 check (salary >= 0), start_on date, note text not null default ''
);
create table public.attendance (
  farm_id uuid not null, id text not null, worker_id text not null, on_date date not null, status text not null check (status in ('present','absent','leave','sick')), at_in text not null default '', at_out text not null default '', note text not null default '',
  check (id = worker_id || '|' || on_date::text)
);
create table public.inventory_moves (
  farm_id uuid not null, id text not null, item_id text not null, moved_on date not null, kind text not null check (kind in ('in','out')), qty numeric not null check (qty > 0), cost numeric(12,2) check (cost >= 0), camel_id text, note text not null default ''
);

-- التشخيص والعمليات وقرار السباق للبيطري بس
create function app.vet_kind(k text) returns boolean language sql immutable set search_path = '' as $$ select k in ('diagnosis','surgery','clearance') $$;
create function app.guard_medical() returns trigger
language plpgsql set search_path = '' as $$
begin
  if (app.vet_kind(new.kind) or (tg_op = 'UPDATE' and app.vet_kind(old.kind))) and not app.can(new.farm_id, 'treatments.approve') then raise exception 'vet_only' using errcode = '42501'; end if;
  if (new.kind = 'clearance') <> (new.status in ('fit','unfit')) then raise exception 'bad_status' using errcode = '23514'; end if;
  return new;
end $$;

do $$
declare r record; t text;
begin
  for r in select * from (values
    ('training_programs','data.read','training.write','training.write','training.write'),
    ('training_sessions','data.read','training.log','training.log','training.log'),
    ('camel_measures','data.read','health.write','health.write','health.write'),
    ('medical_records','health.read','health.write','health.write','health.write'),
    ('medications','data.read','treatments.approve','treatments.approve','treatments.approve'),
    ('medication_logs','data.read','daily.log','daily.log','daily.log'),
    ('worker_files','staff.manage','staff.manage','staff.manage','staff.manage'),
    ('attendance','staff.manage','staff.manage','staff.manage','staff.manage'),
    ('inventory_moves','inventory.read','inventory.write','inventory.write','inventory.write')
  ) v(tbl, r, i, u, d) loop
    t := r.tbl;
    execute format('alter table public.%I add column created_at timestamptz not null default now(), add column created_by uuid, add column updated_at timestamptz not null default now(), add column updated_by uuid, add primary key (farm_id, id), add constraint %I check (char_length(id) between 1 and 200)', t, t||'_id_len');
    execute format('create trigger stamp before insert or update on public.%I for each row execute function app.stamp()', t);
    execute format('create trigger audit after insert or update or delete on public.%I for each row execute function app.write_audit()', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('create policy %I on public.%I for select to authenticated using (farm_id in (select app.farms_with(%L)))', t||'_read', t, r.r);
    execute format('create policy %I on public.%I for insert to authenticated with check (farm_id in (select app.farms_with(%L)))', t||'_add', t, r.i);
    execute format('create policy %I on public.%I for update to authenticated using (farm_id in (select app.farms_with(%L))) with check (farm_id in (select app.farms_with(%L)))', t||'_edit', t, r.u, r.u);
    execute format('create policy %I on public.%I for delete to authenticated using (farm_id in (select app.farms_with(%L)))', t||'_remove', t, r.d);
  end loop;
end $$;
create trigger guard before insert or update on public.medical_records for each row execute function app.guard_medical();
drop policy medical_records_remove on public.medical_records;
create policy medical_records_remove on public.medical_records for delete to authenticated using (farm_id in (select app.farms_with('health.write')) and (not app.vet_kind(kind) or farm_id in (select app.farms_with('treatments.approve'))));
-- المضمّر يرفع صور السباقات
create policy photos_add_races on public.photos for insert to authenticated with check (farm_id in (select app.farms_with('races.write')));

do $$ declare t text; begin
  foreach t in array array['training_sessions','camel_measures','medical_records','medications'] loop
    execute format('alter table public.%I add constraint %I foreign key (farm_id, camel_id) references public.camels(farm_id, id) on delete cascade', t, t||'_camel_fk');
    execute format('create index %I on public.%I(farm_id, camel_id)', t||'_camel_idx', t);
  end loop;
  foreach t in array array['training_programs','training_sessions','medical_records','medications'] loop
    execute format('alter table public.%I add constraint %I check (id ~ ''^[A-Za-z0-9_-]{1,64}$'')', t, t||'_id_shape');
  end loop;
end $$;
alter table public.medication_logs add constraint medication_logs_fk foreign key (farm_id, medication_id) references public.medications(farm_id, id) on delete cascade;
create index medication_logs_idx on public.medication_logs(farm_id, medication_id);
alter table public.worker_files add constraint worker_files_fk foreign key (farm_id, id) references public.workers(farm_id, id) on delete cascade;
alter table public.attendance add constraint attendance_fk foreign key (farm_id, worker_id) references public.workers(farm_id, id) on delete cascade;
create index attendance_worker_idx on public.attendance(farm_id, worker_id, on_date);
alter table public.inventory_moves add constraint inventory_moves_item_fk foreign key (farm_id, item_id) references public.inventory_items(farm_id, id) on delete cascade,
  add constraint inventory_moves_camel_fk foreign key (farm_id, camel_id) references public.camels(farm_id, id) on delete set null (camel_id);
create index inventory_moves_item_idx on public.inventory_moves(farm_id, item_id);
create index inventory_moves_camel_idx on public.inventory_moves(farm_id, camel_id);
create index training_sessions_date_idx on public.training_sessions(farm_id, done_on);

revoke execute on all functions in schema app from public, anon;
grant execute on function app.vet_kind(text) to authenticated;
revoke execute on function public.my_permissions(uuid), public.set_role_permission(uuid,text,text,boolean) from public, anon;
grant execute on function public.my_permissions(uuid), public.set_role_permission(uuid,text,text,boolean) to authenticated;
