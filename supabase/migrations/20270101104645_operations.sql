-- المضمّر: الجداول التشغيلية. كل جدول فيه farm_id، والمفتاح (farm_id, id) يمنع ربط سجل بعزبة ثانية
create table public.camels (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null,
  name text not null check (char_length(name) between 1 and 80), sex text not null default '', age_class text not null default '', coat text not null default '',
  chip text not null default '', born date, breed text not null default '', father text not null default '', mother text not null default '', trainer text not null default '',
  next_vaccine date, photo_id text not null default '', photo_ids jsonb not null default '[]' check (jsonb_typeof(photo_ids) = 'array')
);
create table public.photos (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null,
  data text not null check (data ~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$' and octet_length(data) <= 700000)
);
create table public.camel_weights (
  farm_id uuid not null, id text not null, camel_id text not null, weighed_on date not null, kg numeric not null check (kg > 0 and kg < 2000)
);
create table public.camel_notes (
  farm_id uuid not null, id text not null, camel_id text not null, noted_on date not null, body text not null check (char_length(body) <= 2000)
);
create table public.races (
  farm_id uuid not null, id text not null, camel_id text not null, race_date date not null, track text not null default '', event text not null default '',
  period text not null default '', heat text not null default '', km numeric not null default 0 check (km >= 0 and km <= 50), result_time text not null default '', position text not null default '',
  prep_start date, photo_id text not null default ''
);
create table public.health_reports (
  farm_id uuid not null, id text not null, camel_id text not null, kind text not null check (kind in ('blood','muscle','normal','full','comp')),
  report_date date not null, vals jsonb not null default '[]' check (jsonb_typeof(vals) = 'array'), fecal text not null default '',
  status text not null default 'pending' check (status in ('pending','approved','clear','old')), decided_on date, vet_ref text not null default '', photo_id text not null default ''
);
create table public.treatments (
  farm_id uuid not null, id text not null, camel_id text not null, approved_on date not null, name text not null check (char_length(name) between 1 and 200),
  dose text not null check (char_length(dose) between 1 and 400), times int not null check (times between 1 and 12), days int not null check (days between 1 and 365), note text not null default ''
);
create table public.treatment_logs (
  farm_id uuid not null, id text not null, treatment_id text not null, log_date date not null, at_time text not null default '', worker_id text not null default ''
);
create table public.treatment_assignments (
  farm_id uuid not null, id text not null, worker_id text not null
);
create table public.workers (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null, name text not null check (char_length(name) between 1 and 80)
);
create table public.tasks (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null, type text not null, worker_id text not null default '', all_camels boolean not null default true,
  camel_ids jsonb not null default '[]' check (jsonb_typeof(camel_ids) = 'array'), task_date date not null, at_time text not null default '', repeat text not null default 'once' check (repeat in ('once','daily')), note text not null default ''
);
create table public.task_logs (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null, kind text not null check (kind in ('task','week','race')), ref text not null,
  log_date date not null, item text not null, at_time text not null default '', worker_id text not null default ''
);
create table public.week_schedules (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null, days jsonb not null default '{}' check (jsonb_typeof(days) = 'object'), worker_id text not null default ''
);
create table public.feeding_plans (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null, meals jsonb not null default '{}' check (jsonb_typeof(meals) = 'object')
);
create table public.feeding_logs (
  farm_id uuid not null, id text not null, camel_id text not null, log_date date not null, am text not null default '', noon text not null default '', pm text not null default '',
  water numeric check (water >= 0 and water < 1000), worker_id text not null default ''
);
create table public.farm_settings (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null check (id in ('types','prep','prepDays','plan','foods')), value jsonb not null
);
-- جاهزة للمرحلة الياية، ما لها واجهة للحين
create table public.expenses (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null, spent_on date not null, category text not null default '', amount numeric(12,2) not null check (amount >= 0), note text not null default '', camel_id text
);
create table public.inventory_items (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null, name text not null, unit text not null default '', quantity numeric not null default 0, low_at numeric
);

-- من سوّى التعديل ومتى: القاعدة تكتبها، مب التطبيق
create function app.stamp() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now(); new.updated_by := (select auth.uid());
  if tg_op = 'INSERT' then new.created_at := now(); new.created_by := new.updated_by;
  else
    if new.farm_id <> old.farm_id or new.id <> old.id then raise exception 'id_is_fixed' using errcode = '42501'; end if;
    new.created_at := old.created_at; new.created_by := old.created_by;
  end if;
  return new;
end $$;

-- الاعتماد الطبي للبيطري بس، حتى لو الطلب جاي من خارج التطبيق
create function app.guard_report() returns trigger
language plpgsql set search_path = '' as $$
begin
  if app.can(new.farm_id, 'treatments.approve') then return new; end if;
  if tg_op = 'INSERT' then
    if new.status in ('approved','clear') then raise exception 'vet_only' using errcode = '42501'; end if;
  elsif (new.status is distinct from old.status and (new.status in ('approved','clear') or old.status in ('approved','clear')))
     or new.decided_on is distinct from old.decided_on
     or (old.status in ('approved','clear') and (new.vals is distinct from old.vals or new.camel_id is distinct from old.camel_id or new.vet_ref is distinct from old.vet_ref)) then
    raise exception 'vet_only' using errcode = '42501';
  end if;
  return new;
end $$;

do $$
declare r record; t text;
begin
  for r in select * from (values
    -- الجدول، المشاهدة، الإضافة، التعديل، الحذف
    ('camels','data.read','camels.write','camels.write','camels.delete'),
    ('photos','data.read','camels.write','','camels.write'),
    ('camel_weights','data.read','health.write','health.write','health.write'),
    ('camel_notes','health.read','health.write','health.write','health.write'),
    ('races','data.read','races.write','races.write','races.write'),
    ('health_reports','health.read','health.write','health.write','camels.delete'),
    ('treatments','data.read','treatments.approve','treatments.approve','treatments.approve'),
    ('treatment_logs','data.read','daily.log','daily.log','daily.log'),
    ('treatment_assignments','data.read','training.write','training.write','training.write'),
    ('workers','data.read','training.write','training.write','training.write'),
    ('tasks','data.read','training.write','training.write','training.write'),
    ('task_logs','data.read','daily.log','daily.log','daily.log'),
    ('week_schedules','data.read','training.write','training.write','training.write'),
    ('feeding_plans','data.read','feeding.write','feeding.write','feeding.write'),
    ('feeding_logs','data.read','daily.log','daily.log','daily.log'),
    ('farm_settings','data.read','training.write','training.write','training.write'),
    ('expenses','finance.read','finance.write','finance.write','finance.write'),
    ('inventory_items','finance.read','finance.write','finance.write','finance.write')
  ) v(tbl, r, i, u, d) loop
    t := r.tbl;
    execute format('alter table public.%I add column created_at timestamptz not null default now(), add column created_by uuid, add column updated_at timestamptz not null default now(), add column updated_by uuid, add primary key (farm_id, id), add constraint %I check (char_length(id) between 1 and 200)', t, t||'_id_len');
    execute format('create trigger stamp before insert or update on public.%I for each row execute function app.stamp()', t);
    execute format('create trigger audit after insert or update or delete on public.%I for each row execute function app.write_audit()', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, delete on public.%I to authenticated', t);
    execute format('create policy %I on public.%I for select to authenticated using (farm_id in (select app.farms_with(%L)))', t||'_read', t, r.r);
    execute format('create policy %I on public.%I for insert to authenticated with check (farm_id in (select app.farms_with(%L)))', t||'_add', t, r.i);
    if r.u <> '' then
      execute format('grant update on public.%I to authenticated', t);
      execute format('create policy %I on public.%I for update to authenticated using (farm_id in (select app.farms_with(%L))) with check (farm_id in (select app.farms_with(%L)))', t||'_edit', t, r.u, r.u);
    end if;
    execute format('create policy %I on public.%I for delete to authenticated using (farm_id in (select app.farms_with(%L)))', t||'_remove', t, r.d);
  end loop;
end $$;
create trigger guard before insert or update on public.health_reports for each row execute function app.guard_report();
-- البيطري يرفع صورة التقرير
create policy photos_add_health on public.photos for insert to authenticated with check (farm_id in (select app.farms_with('health.write')));

alter table public.camels add constraint camels_id_shape check (id ~ '^[A-Za-z0-9_-]{1,64}$');
alter table public.races add constraint races_id_shape check (id ~ '^[A-Za-z0-9_-]{1,64}$');
alter table public.health_reports add constraint health_reports_id_shape check (id ~ '^[A-Za-z0-9_-]{1,64}$');
alter table public.tasks add constraint tasks_id_shape check (id ~ '^[A-Za-z0-9_-]{1,64}$');
alter table public.workers add constraint workers_id_shape check (id ~ '^[A-Za-z0-9_-]{1,64}$');

do $$ declare t text; begin
  foreach t in array array['camel_weights','camel_notes','races','health_reports','feeding_logs'] loop
    execute format('alter table public.%I add constraint %I foreign key (farm_id, camel_id) references public.camels(farm_id, id) on delete cascade', t, t||'_camel_fk');
    execute format('create index %I on public.%I(farm_id, camel_id)', t||'_camel_idx', t);
  end loop;
end $$;
alter table public.treatments add constraint treatments_report_fk foreign key (farm_id, id) references public.health_reports(farm_id, id) on delete cascade;
alter table public.treatment_logs add constraint treatment_logs_fk foreign key (farm_id, treatment_id) references public.treatments(farm_id, id) on delete cascade;
create index treatment_logs_idx on public.treatment_logs(farm_id, treatment_id);
alter table public.expenses add constraint expenses_camel_fk foreign key (farm_id, camel_id) references public.camels(farm_id, id) on delete set null (camel_id);
create index expenses_camel_idx on public.expenses(farm_id, camel_id);
create index expenses_date_idx on public.expenses(farm_id, spent_on desc);
create index races_date_idx on public.races(farm_id, race_date);
create index feeding_logs_date_idx on public.feeding_logs(farm_id, log_date);
create index task_logs_date_idx on public.task_logs(farm_id, log_date);
revoke execute on all functions in schema app from public, anon;
