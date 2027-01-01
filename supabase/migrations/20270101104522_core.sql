-- المضمّر: المستخدمين والعزب والعضوية والدعوات والصلاحيات وسجل العمليات
create schema if not exists app;
revoke all on schema app from public;
grant usage on schema app to authenticated;

-- ============ الجداول الأساسية ============
create table public.users (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '' check (char_length(full_name) <= 80),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.roles (
  id text primary key,
  name_ar text not null,
  invitable boolean not null default true
);
create table public.permissions (
  id text primary key,
  name_ar text not null
);
create table public.role_permissions (
  role_id text not null references public.roles(id) on delete cascade,
  permission_id text not null references public.permissions(id) on delete cascade,
  primary key (role_id, permission_id)
);
create index role_permissions_permission_idx on public.role_permissions(permission_id);

create table public.farms (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(btrim(name)) between 1 and 80),
  place text not null default '' check (char_length(place) <= 80),
  emirate text not null default '' check (char_length(emirate) <= 40),
  owner_id uuid not null references public.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index farms_owner_idx on public.farms(owner_id);

create table public.farm_members (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  role_id text not null references public.roles(id),
  status text not null default 'active' check (status in ('active','removed')),
  joined_at timestamptz not null default now(),
  removed_at timestamptz,
  removed_by uuid,
  unique (farm_id, user_id)
);
create unique index farm_members_one_owner on public.farm_members(farm_id) where role_id = 'owner' and status = 'active';
create index farm_members_user_idx on public.farm_members(user_id, status);
create index farm_members_role_idx on public.farm_members(role_id);

create table public.farm_invitations (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  role_id text not null references public.roles(id) check (role_id <> 'owner'),
  label text not null default '' check (char_length(label) <= 80),
  code_hash bytea not null unique,
  status text not null default 'pending' check (status in ('pending','accepted','revoked')),
  expires_at timestamptz not null,
  created_by uuid not null,
  created_at timestamptz not null default now(),
  accepted_by uuid,
  accepted_at timestamptz
);
create index farm_invitations_farm_idx on public.farm_invitations(farm_id, status);
create index farm_invitations_role_idx on public.farm_invitations(role_id);

create table public.ownership_transfers (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  from_user uuid not null,
  to_user uuid not null,
  status text not null default 'pending' check (status in ('pending','accepted','declined','cancelled')),
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  check (from_user <> to_user)
);
create unique index ownership_transfers_one_pending on public.ownership_transfers(farm_id) where status = 'pending';

-- الاشتراك للعزبة، مب للمستخدم
create table public.subscriptions (
  farm_id uuid primary key references public.farms(id) on delete cascade,
  plan text not null default 'free',
  status text not null default 'active' check (status in ('trialing','active','past_due','cancelled')),
  current_period_end timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- بدون مفتاح أجنبي على العزبة أو المستخدم: السجل يبقى حتى لو انحذفوا
create table public.audit_logs (
  id bigint generated always as identity primary key,
  farm_id uuid not null,
  actor_id uuid,
  actor_name text not null default '',
  action text not null check (action in ('insert','update','delete')),
  table_name text not null,
  row_id text not null,
  changed text[] not null default '{}',
  old_data jsonb,
  new_data jsonb,
  at timestamptz not null default now()
);
create index audit_logs_farm_idx on public.audit_logs(farm_id, id desc);

-- ============ الأدوار والصلاحيات ============
insert into public.roles(id, name_ar, invitable) values
  ('owner','المالك',false),('manager','العائلة',true),('worker','عامل',true),('vet','بيطري',true);
insert into public.permissions(id, name_ar) values
  ('farm.update','تعديل بيانات العزبة'),('members.read','مشاهدة الأعضاء'),('members.manage','إدارة العضويات والدعوات'),
  ('subscription.read','مشاهدة الاشتراك'),('ownership.transfer','نقل الملكية'),('audit.read','مشاهدة سجل العمليات'),
  ('data.read','مشاهدة بيانات العزبة'),('camels.write','إضافة وتعديل المطايا'),('camels.delete','حذف مطية'),
  ('races.write','السباقات'),('training.write','التضمير والمهام والعمال'),('feeding.write','مقادير الأكل'),
  ('daily.log','تسجيل الشغل اليومي'),('health.read','مشاهدة الفحوصات'),('health.write','إضافة الفحوصات والأوزان والملاحظات'),
  ('treatments.approve','اعتماد العلاج'),('finance.read','مشاهدة المصاريف والمخزون'),('finance.write','إدارة المصاريف والمخزون');
insert into public.role_permissions(role_id, permission_id)
  select 'owner', id from public.permissions where id <> 'treatments.approve'
  union all select 'manager', id from public.permissions where id in ('members.read','audit.read','data.read','camels.write','races.write','training.write','feeding.write','daily.log','health.read','health.write','finance.read','finance.write')
  union all select 'vet', id from public.permissions where id in ('data.read','health.read','health.write','treatments.approve')
  union all select 'worker', id from public.permissions where id in ('data.read','daily.log');

-- ============ دوال الصلاحيات ============
create function app.farms_with(p text) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select m.farm_id from public.farm_members m
  join public.role_permissions rp on rp.role_id = m.role_id
  where m.user_id = (select auth.uid()) and m.status = 'active' and rp.permission_id = p
$$;
create function app.my_farms() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select m.farm_id from public.farm_members m where m.user_id = (select auth.uid()) and m.status = 'active'
$$;
create function app.can(f uuid, p text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from app.farms_with(p) x where x = f)
$$;
create function app.teammates() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select m.user_id from public.farm_members m where m.farm_id in (select app.farms_with('members.read'))
$$;

-- ============ سجل العمليات ============
create function app.write_audit() returns trigger
language plpgsql security definer set search_path = '' as $$
declare o jsonb; n jsonb; c text[]; f uuid; r text; uid uuid := (select auth.uid());
  hide constant text[] := array['code_hash','data','updated_at','updated_by'];
begin
  if tg_op <> 'INSERT' then o := to_jsonb(old); end if;
  if tg_op <> 'DELETE' then n := to_jsonb(new); end if;
  if tg_table_name = 'farms' then f := coalesce(n->>'id', o->>'id')::uuid; else f := coalesce(n->>'farm_id', o->>'farm_id')::uuid; end if;
  r := coalesce(n->>'id', o->>'id', f::text);
  o := o - hide; n := n - hide;
  if tg_op = 'UPDATE' then
    select coalesce(array_agg(k.key order by k.key), '{}') into c from jsonb_each(n) k where k.value is distinct from o->k.key;
    if c = '{}' then return null; end if;
  end if;
  insert into public.audit_logs(farm_id, actor_id, actor_name, action, table_name, row_id, changed, old_data, new_data)
  values (f, uid, coalesce((select u.full_name from public.users u where u.id = uid), ''), lower(tg_op), tg_table_name, r, coalesce(c, '{}'), o, n);
  return null;
end $$;
create function app.audit_is_append_only() returns trigger
language plpgsql set search_path = '' as $$ begin raise exception 'audit_logs is append-only' using errcode = '42501'; end $$;
create trigger audit_no_change before update or delete on public.audit_logs for each row execute function app.audit_is_append_only();
create trigger audit_no_truncate before truncate on public.audit_logs for each statement execute function app.audit_is_append_only();

create function app.touch() returns trigger
language plpgsql set search_path = '' as $$ begin new.updated_at := now(); return new; end $$;
create trigger touch before update on public.users for each row execute function app.touch();
create trigger touch before update on public.farms for each row execute function app.touch();
create trigger touch before update on public.subscriptions for each row execute function app.touch();
create trigger audit after insert or update or delete on public.farms for each row execute function app.write_audit();
create trigger audit after insert or update or delete on public.farm_members for each row execute function app.write_audit();
create trigger audit after insert or update or delete on public.farm_invitations for each row execute function app.write_audit();
create trigger audit after insert or update or delete on public.ownership_transfers for each row execute function app.write_audit();
create trigger audit after insert or update or delete on public.subscriptions for each row execute function app.write_audit();

-- حساب المستخدم ينشأ تلقائياً مع التسجيل
create function app.on_signup() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.users(id, full_name) values (new.id, left(btrim(coalesce(new.raw_user_meta_data->>'full_name', '')), 80)) on conflict do nothing;
  return new;
end $$;
create trigger almudammer_on_signup after insert on auth.users for each row execute function app.on_signup();

-- ============ عمليات العضوية ============
create function app.need_user() returns uuid
language plpgsql stable set search_path = '' as $$
declare u uuid := auth.uid(); begin if u is null then raise exception 'not_signed_in' using errcode = '42501'; end if; return u; end $$;
create function app.need(f uuid, p text) returns void
language plpgsql stable set search_path = '' as $$
begin perform app.need_user(); if not app.can(f, p) then raise exception 'not_allowed' using errcode = '42501'; end if; end $$;
create function app.hash_code(c text) returns bytea
language sql immutable set search_path = '' as $$
  select sha256(convert_to(upper(regexp_replace(c, '[^A-Za-z0-9]', '', 'g')), 'UTF8'))
$$;

create function public.create_farm(p_name text, p_place text default '', p_emirate text default '') returns uuid
language plpgsql security definer set search_path = '' as $$
declare u uuid := app.need_user(); f uuid;
begin
  perform pg_advisory_xact_lock(hashtextextended(u::text, 1));
  if (select count(*) from public.farms where owner_id = u) >= 10 then raise exception 'too_many_farms'; end if;
  insert into public.farms(name, place, emirate, owner_id) values (btrim(p_name), btrim(coalesce(p_place,'')), coalesce(p_emirate,''), u) returning id into f;
  insert into public.farm_members(farm_id, user_id, role_id) values (f, u, 'owner');
  insert into public.subscriptions(farm_id) values (f);
  return f;
end $$;

-- الرمز يرجع مرة وحدة، والقاعدة تحفظ بصمته بس
create function public.create_invitation(p_farm uuid, p_role text, p_label text default '') returns table(id uuid, code text, expires_at timestamptz)
language plpgsql security definer set search_path = '' as $$
declare u uuid := app.need_user(); b bytea; c text := ''; a constant text := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ'; i int; v_id uuid; v_exp timestamptz := now() + interval '7 days';
begin
  perform app.need(p_farm, 'members.manage');
  if not exists (select 1 from public.roles r where r.id = p_role and r.invitable) then raise exception 'bad_role'; end if;
  perform pg_advisory_xact_lock(hashtextextended(p_farm::text, 2));
  if (select count(*) from public.farm_invitations x where x.farm_id = p_farm and x.status = 'pending' and x.expires_at > now()) >= 30 then raise exception 'too_many_invitations'; end if;
  b := sha256(convert_to(gen_random_uuid()::text || gen_random_uuid()::text, 'UTF8'));
  for i in 0..11 loop c := c || substr(a, (get_byte(b, i) % 32) + 1, 1); end loop;
  insert into public.farm_invitations(farm_id, role_id, label, code_hash, expires_at, created_by)
  values (p_farm, p_role, left(btrim(coalesce(p_label,'')), 80), app.hash_code(c), v_exp, u) returning farm_invitations.id into v_id;
  return query select v_id, substr(c,1,4)||'-'||substr(c,5,4)||'-'||substr(c,9,4), v_exp;
end $$;

create function public.peek_invitation(p_code text) returns table(farm_name text, role_id text, role_name text, invited_by text)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform app.need_user();
  return query select f.name, r.id, r.name_ar, coalesce(u.full_name, '') from public.farm_invitations i
    join public.farms f on f.id = i.farm_id join public.roles r on r.id = i.role_id left join public.users u on u.id = i.created_by
    where i.code_hash = app.hash_code(p_code) and i.status = 'pending' and i.expires_at > now();
  if not found then raise exception 'invalid_code'; end if;
end $$;

create function public.accept_invitation(p_code text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare u uuid := app.need_user(); i public.farm_invitations; m public.farm_members;
begin
  select * into i from public.farm_invitations x where x.code_hash = app.hash_code(p_code) for update;
  if i.id is null or i.status <> 'pending' or i.expires_at <= now() then raise exception 'invalid_code'; end if;
  select * into m from public.farm_members x where x.farm_id = i.farm_id and x.user_id = u for update;
  if m.status = 'active' then raise exception 'already_member'; end if;
  insert into public.farm_members(farm_id, user_id, role_id) values (i.farm_id, u, i.role_id)
    on conflict (farm_id, user_id) do update set role_id = excluded.role_id, status = 'active', joined_at = now(), removed_at = null, removed_by = null;
  -- العامل يطلع في قائمة العمال بروحه
  if i.role_id = 'worker' then
    insert into public.workers(farm_id, id, name) select i.farm_id, 'm'||replace(u::text,'-',''), coalesce(nullif(x.full_name,''),'عامل') from public.users x where x.id = u
      on conflict (farm_id, id) do nothing;
  end if;
  update public.farm_invitations set status = 'accepted', accepted_by = u, accepted_at = now() where id = i.id;
  return i.farm_id;
end $$;

create function public.revoke_invitation(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare f uuid;
begin
  perform app.need_user();
  select farm_id into f from public.farm_invitations where id = p_id;
  if f is null then raise exception 'not_allowed' using errcode = '42501'; end if;
  perform app.need(f, 'members.manage');
  update public.farm_invitations set status = 'revoked' where id = p_id and status = 'pending';
end $$;

create function public.remove_member(p_farm uuid, p_user uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := app.need_user();
begin
  if p_user is distinct from u then perform app.need(p_farm, 'members.manage'); end if;  -- العضو يقدر يطلع بروحه
  if exists (select 1 from public.farm_members where farm_id = p_farm and user_id = p_user and role_id = 'owner' and status = 'active') then raise exception 'owner_cannot_leave'; end if;
  update public.farm_members set status = 'removed', removed_at = now(), removed_by = u where farm_id = p_farm and user_id = p_user and status = 'active';
  if not found then raise exception 'not_member'; end if;
  update public.ownership_transfers set status = 'cancelled', decided_at = now() where farm_id = p_farm and to_user = p_user and status = 'pending';
end $$;

create function public.set_member_role(p_farm uuid, p_user uuid, p_role text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform app.need(p_farm, 'members.manage');
  if not exists (select 1 from public.roles where id = p_role and invitable) then raise exception 'bad_role'; end if;
  update public.farm_members set role_id = p_role where farm_id = p_farm and user_id = p_user and status = 'active' and role_id <> 'owner';
  if not found then raise exception 'not_member'; end if;
end $$;

-- نقل الملكية: المالك يطلب، والعضو الثاني يوافق، وكل خطوة في السجل
create function public.request_ownership_transfer(p_farm uuid, p_to uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare u uuid := app.need_user(); t uuid;
begin
  perform app.need(p_farm, 'ownership.transfer');
  if not exists (select 1 from public.farm_members where farm_id = p_farm and user_id = p_to and status = 'active' and role_id = 'manager') then raise exception 'must_be_family'; end if;
  update public.ownership_transfers set status = 'cancelled', decided_at = now() where farm_id = p_farm and status = 'pending';
  insert into public.ownership_transfers(farm_id, from_user, to_user) values (p_farm, u, p_to) returning id into t;
  return t;
end $$;
create function public.respond_ownership_transfer(p_id uuid, p_accept boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := app.need_user(); t public.ownership_transfers;
begin
  select * into t from public.ownership_transfers where id = p_id for update;
  if t.id is null or t.status <> 'pending' or t.to_user <> u then raise exception 'not_allowed' using errcode = '42501'; end if;
  if not p_accept then update public.ownership_transfers set status = 'declined', decided_at = now() where id = p_id; return; end if;
  if not exists (select 1 from public.farm_members where farm_id = t.farm_id and user_id = t.from_user and role_id = 'owner' and status = 'active')
     or not exists (select 1 from public.farm_members where farm_id = t.farm_id and user_id = u and status = 'active') then raise exception 'not_allowed' using errcode = '42501'; end if;
  update public.farm_members set role_id = 'manager' where farm_id = t.farm_id and user_id = t.from_user;
  update public.farm_members set role_id = 'owner' where farm_id = t.farm_id and user_id = u;
  update public.farms set owner_id = u where id = t.farm_id;
  update public.ownership_transfers set status = 'accepted', decided_at = now() where id = p_id;
end $$;
create function public.cancel_ownership_transfer(p_farm uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform app.need(p_farm, 'ownership.transfer');
  update public.ownership_transfers set status = 'cancelled', decided_at = now() where farm_id = p_farm and status = 'pending';
end $$;

-- رقم يتغير مع كل تعديل، عشان التطبيق يعرف متى يحمّل
create function public.farm_revision(p_farm uuid) returns text
language plpgsql stable security definer set search_path = '' as $$
begin
  if p_farm not in (select app.my_farms()) then raise exception 'not_allowed' using errcode = '42501'; end if;
  return (select coalesce(max(id),0)||':'||count(*) from public.audit_logs where farm_id = p_farm);
end $$;

-- ============ RLS ============
do $$ declare t text; begin
  foreach t in array array['users','roles','permissions','role_permissions','farms','farm_members','farm_invitations','ownership_transfers','subscriptions','audit_logs'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;
grant select on public.users, public.roles, public.permissions, public.role_permissions, public.farms, public.farm_members, public.ownership_transfers, public.subscriptions, public.audit_logs to authenticated;
grant select (id, farm_id, role_id, label, status, expires_at, created_by, created_at, accepted_by, accepted_at) on public.farm_invitations to authenticated;
grant update (full_name) on public.users to authenticated;
grant update (name, place, emirate) on public.farms to authenticated;

create policy users_read on public.users for select to authenticated using (id = (select auth.uid()) or id in (select app.teammates()));
create policy users_edit on public.users for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy roles_read on public.roles for select to authenticated using (true);
create policy permissions_read on public.permissions for select to authenticated using (true);
create policy role_permissions_read on public.role_permissions for select to authenticated using (true);
create policy farms_read on public.farms for select to authenticated using (id in (select app.my_farms()));
create policy farms_edit on public.farms for update to authenticated using (id in (select app.farms_with('farm.update'))) with check (id in (select app.farms_with('farm.update')));
create policy members_read on public.farm_members for select to authenticated using (user_id = (select auth.uid()) or farm_id in (select app.farms_with('members.read')));
create policy invitations_read on public.farm_invitations for select to authenticated using (farm_id in (select app.farms_with('members.manage')));
create policy transfers_read on public.ownership_transfers for select to authenticated using (to_user = (select auth.uid()) or farm_id in (select app.farms_with('ownership.transfer')));
create policy subscriptions_read on public.subscriptions for select to authenticated using (farm_id in (select app.farms_with('subscription.read')));
create policy audit_read on public.audit_logs for select to authenticated using (farm_id in (select app.farms_with('audit.read')));

revoke execute on all functions in schema app from public, anon;
grant execute on function app.farms_with(text), app.my_farms(), app.teammates(), app.can(uuid, text) to authenticated;
do $$ declare f text; begin
  foreach f in array array['create_farm(text,text,text)','create_invitation(uuid,text,text)','peek_invitation(text)','accept_invitation(text)','revoke_invitation(uuid)','remove_member(uuid,uuid)','set_member_role(uuid,uuid,text)','request_ownership_transfer(uuid,uuid)','respond_ownership_transfer(uuid,boolean)','cancel_ownership_transfer(uuid)','farm_revision(uuid)'] loop
    execute 'revoke execute on function public.'||f||' from public, anon';
    execute 'grant execute on function public.'||f||' to authenticated';
  end loop;
end $$;
