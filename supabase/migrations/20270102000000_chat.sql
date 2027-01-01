-- المضمّر: الشات الصوتي والأوامر والملاحظات.
-- دفعة وحدة. أي خطأ يتراجع عن الكل، وإعادة التشغيل ترفض من أول سطر.
set lock_timeout = '5s';
do $$ begin
  if to_regclass('public.worker_pay') is null then raise exception 'preflight: ترحيل audit_hardening ناقص'; end if;
  if to_regclass('public.chat_messages') is not null then raise exception 'preflight: هذا الترحيل مطبق من قبل'; end if;
end $$;

insert into public.permissions(id, name_ar) values ('chat.workers', 'محادثة العمال وأوامرهم'), ('chat.vet', 'محادثة البيطري'), ('notes.read', 'مشاهدة الملاحظات'), ('notes.write', 'كتابة الملاحظات');
update public.permissions set requires = 'notes.read' where id = 'notes.write';
insert into public.role_permissions(role_id, permission_id)
  select r, p from unnest(array['owner','manager']) r, unnest(array['chat.workers','chat.vet']) p
  union all select r, p from unnest(array['owner','manager','trainer','vet']) r, unnest(array['notes.read','notes.write']) p;

-- ============ الملفات: صوت وصور. scope = chat تنمسح بعد 90 يوم، وnote تبقى ============
create table public.chat_files (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null check (id ~ '^[A-Za-z0-9_-]{1,64}$'),
  scope text not null check (scope in ('chat','note')), peer uuid, channel text check (channel in ('worker','vet')),
  data text not null check (data ~ '^data:(audio/(mp4|webm|ogg|mpeg)|image/(jpeg|png|webp));base64,[A-Za-z0-9+/=]+$' and octet_length(data) <= 1400000),
  seconds int not null default 0 check (seconds between 0 and 120), created_at timestamptz not null default now(), created_by uuid,
  primary key (farm_id, id), check ((scope = 'chat') = (peer is not null and channel is not null))
);
create index chat_files_old_idx on public.chat_files(farm_id, scope, created_at);

-- peer: العامل أو البيطري صاحب المحادثة. الطرف الثاني كل من عنده صلاحية هالقناة
create table public.chat_messages (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null check (id ~ '^[A-Za-z0-9_-]{1,64}$'),
  peer uuid not null, channel text not null check (channel in ('worker','vet')), sender uuid not null, sender_name text not null default '',
  kind text not null check (kind in ('text','voice','photo','cmd')), code text not null default '' check (code ~ '^[a-z0-9_]{0,30}$'), body text not null default '' check (char_length(body) <= 2000),
  camel_id text, file_id text, med_ref text not null default '', made_at timestamptz not null default now(), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  heard_at timestamptz, answer text check (answer in ('done','unclear','problem')), answered_at timestamptz,
  primary key (farm_id, id), check (kind <> 'text' or btrim(body) <> ''), check ((kind = 'cmd') = (code <> '')),
  constraint chat_messages_camel_fk foreign key (farm_id, camel_id) references public.camels(farm_id, id) on delete set null (camel_id),
  constraint chat_messages_file_fk foreign key (farm_id, file_id) references public.chat_files(farm_id, id) on delete set null (file_id)
);
create index chat_messages_new_idx on public.chat_messages(farm_id, updated_at);
create index chat_messages_thread_idx on public.chat_messages(farm_id, peer, created_at);
create index chat_messages_camel_idx on public.chat_messages(farm_id, camel_id);
create index chat_messages_file_idx on public.chat_messages(farm_id, file_id);

-- أصوات الأوامر الجاهزة: رقمها لغة|أمر
create table public.chat_phrases (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null check (id ~ '^(ur|bn|ar)\|[a-z0-9_]{1,30}$'),
  data text not null check (data ~ '^data:audio/(mp4|webm|ogg|mpeg);base64,[A-Za-z0-9+/=]+$' and octet_length(data) <= 400000),
  created_at timestamptz not null default now(), created_by uuid, updated_at timestamptz not null default now(), updated_by uuid, primary key (farm_id, id)
);
create table public.farm_notes (
  farm_id uuid not null references public.farms(id) on delete cascade, id text not null check (id ~ '^[A-Za-z0-9_-]{1,64}$'),
  camel_id text, body text not null default '' check (char_length(body) <= 4000), file_id text, author text not null default '',
  created_at timestamptz not null default now(), created_by uuid, updated_at timestamptz not null default now(), updated_by uuid,
  primary key (farm_id, id), check (btrim(body) <> '' or file_id is not null),
  constraint farm_notes_camel_fk foreign key (farm_id, camel_id) references public.camels(farm_id, id) on delete cascade,
  constraint farm_notes_file_fk foreign key (farm_id, file_id) references public.chat_files(farm_id, id)
);
create index farm_notes_camel_idx on public.farm_notes(farm_id, camel_id);
create index farm_notes_file_idx on public.farm_notes(farm_id, file_id);

-- ============ القواعد ============
-- يرجع القناة إذا المستخدم يقدر يرسل في هالمحادثة، وإلا يرفض
create function app.chat_gate(f uuid, p uuid) returns text
language plpgsql stable security definer set search_path = '' as $$
declare u uuid := (select auth.uid()); r text;
begin
  select m.role_id into r from public.farm_members m where m.farm_id = f and m.user_id = p and m.status = 'active';
  if r is null or r not in ('worker','vet') or not (u = p or app.can(f, case r when 'worker' then 'chat.workers' else 'chat.vet' end)) then raise exception 'not_allowed' using errcode = '42501'; end if;
  return r;
end $$;
create function app.chat_sees(f uuid, p uuid, c text) returns boolean
language sql stable set search_path = '' as $$
  select (p = (select auth.uid()) and f in (select app.my_farms())) or (c = 'worker' and f in (select app.farms_with('chat.workers'))) or (c = 'vet' and f in (select app.farms_with('chat.vet')))
$$;
create function app.guard_chat_file() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.created_at := now(); new.created_by := (select auth.uid());
  if new.scope = 'chat' then new.channel := app.chat_gate(new.farm_id, new.peer); else new.peer := null; new.channel := null; if not app.can(new.farm_id, 'notes.write') then raise exception 'not_allowed' using errcode = '42501'; end if; end if;
  if (select count(*) from public.chat_files x where x.farm_id = new.farm_id and x.created_by = new.created_by and x.created_at > now() - interval '1 day') >= 300 then raise exception 'too_many'; end if;
  delete from public.chat_files x where x.farm_id = new.farm_id and x.scope = 'chat' and x.created_at < now() - interval '90 days';
  return new;
end $$;
create trigger guard before insert on public.chat_files for each row execute function app.guard_chat_file();

create function app.guard_chat() returns trigger
language plpgsql security definer set search_path = '' as $$
declare u uuid := (select auth.uid()); k text; i text;
begin
  new.channel := app.chat_gate(new.farm_id, new.peer);
  new.sender := u; new.sender_name := coalesce((select x.full_name from public.users x where x.id = u), '');
  new.created_at := now(); new.updated_at := now(); new.made_at := greatest(least(new.made_at, now()), now() - interval '7 days');
  new.heard_at := null; new.answer := null; new.answered_at := null;
  if new.kind in ('voice','photo') and new.file_id is null then raise exception 'bad_file' using errcode = '23514'; end if;
  if new.file_id is not null and not exists (select 1 from public.chat_files x where x.farm_id = new.farm_id and x.id = new.file_id and x.scope = 'chat' and x.peer = new.peer and x.channel = new.channel) then raise exception 'bad_file' using errcode = '23514'; end if;
  -- أمر الدواء لازم يكون من وصفة مسجلة لنفس المطية وشغالة اليوم
  if new.kind = 'cmd' and new.code = 'med' then
    k := split_part(new.med_ref, ':', 1); i := substr(new.med_ref, length(k) + 2);
    if u = new.peer or new.camel_id is null or not (
      (k = 'm' and exists (select 1 from public.medications x where x.farm_id = new.farm_id and x.id = i and x.camel_id = new.camel_id and current_date + 1 >= x.start_on and current_date - 1 < x.start_on + x.days))
      or (k = 't' and exists (select 1 from public.treatments x where x.farm_id = new.farm_id and x.id = i and x.camel_id = new.camel_id and current_date - 1 < x.approved_on + x.days))) then raise exception 'med_needs_vet' using errcode = '23514'; end if;
  else new.med_ref := ''; end if;
  return new;
end $$;
create trigger guard before insert on public.chat_messages for each row execute function app.guard_chat();

-- سمعها: الطرف الثاني بس. الجواب: صاحب المحادثة بس، على رسالة وصلته
create function public.chat_heard(p_farm uuid, p_ids text[]) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := app.need_user();
begin
  update public.chat_messages m set heard_at = now(), updated_at = now()
    where m.farm_id = p_farm and m.id = any(p_ids) and m.heard_at is null and m.sender <> u and app.chat_sees(m.farm_id, m.peer, m.channel) and (m.sender = m.peer or m.peer = u);
end $$;
create function public.chat_answer(p_farm uuid, p_id text, p_answer text) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := app.need_user();
begin
  if p_answer is null or p_answer not in ('done','unclear','problem') then raise exception 'bad_value'; end if;
  update public.chat_messages m set answer = p_answer, answered_at = now(), heard_at = coalesce(m.heard_at, now()), updated_at = now()
    where m.farm_id = p_farm and m.id = p_id and m.peer = u and m.sender <> u and m.farm_id in (select app.my_farms());
  if not found then raise exception 'not_allowed' using errcode = '42501'; end if;
end $$;

create function app.note_author() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then new.author := coalesce((select x.full_name from public.users x where x.id = (select auth.uid())), ''); else new.author := old.author; end if;
  if new.file_id is not null and not exists (select 1 from public.chat_files x where x.farm_id = new.farm_id and x.id = new.file_id and x.scope = 'note') then raise exception 'bad_file' using errcode = '23514'; end if;
  return new;
end $$;
create trigger author before insert or update on public.farm_notes for each row execute function app.note_author();
create function app.drop_note_file() returns trigger
language plpgsql security definer set search_path = '' as $$
begin if old.file_id is not null then delete from public.chat_files where farm_id = old.farm_id and id = old.file_id and scope = 'note'; end if; return null; end $$;
create trigger drop_file after delete on public.farm_notes for each row execute function app.drop_note_file();

do $$ declare t text; begin
  foreach t in array array['chat_phrases','farm_notes'] loop
    execute format('create trigger stamp before insert or update on public.%I for each row execute function app.stamp()', t);
    execute format('create trigger audit after insert or update or delete on public.%I for each row execute function app.write_audit()', t);
  end loop;
  foreach t in array array['chat_files','chat_messages','chat_phrases','farm_notes'] loop
    execute format('alter table public.%I enable row level security', t); execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;
insert into app.audit_scopes(table_name, permission_id) values ('chat_phrases', 'data.read'), ('farm_notes', 'notes.read');

-- ============ RLS. الرسالة ما تنعدل ولا تنحذف ============
grant select, insert on public.chat_files, public.chat_messages to authenticated;
grant select, insert, update, delete on public.chat_phrases, public.farm_notes to authenticated;
create policy chat_files_read on public.chat_files for select to authenticated using ((scope = 'chat' and app.chat_sees(farm_id, peer, channel)) or (scope = 'note' and farm_id in (select app.farms_with('notes.read'))));
create policy chat_files_add on public.chat_files for insert to authenticated with check (farm_id in (select app.my_farms()));
create policy chat_messages_read on public.chat_messages for select to authenticated using (app.chat_sees(farm_id, peer, channel));
create policy chat_messages_add on public.chat_messages for insert to authenticated with check (farm_id in (select app.my_farms()));
create policy chat_phrases_read on public.chat_phrases for select to authenticated using (farm_id in (select app.farms_with('data.read')));
create policy chat_phrases_add on public.chat_phrases for insert to authenticated with check (farm_id in (select app.farms_with('chat.workers')));
create policy chat_phrases_edit on public.chat_phrases for update to authenticated using (farm_id in (select app.farms_with('chat.workers'))) with check (farm_id in (select app.farms_with('chat.workers')));
create policy chat_phrases_remove on public.chat_phrases for delete to authenticated using (farm_id in (select app.farms_with('chat.workers')));
create policy farm_notes_read on public.farm_notes for select to authenticated using (farm_id in (select app.farms_with('notes.read')));
create policy farm_notes_add on public.farm_notes for insert to authenticated with check (farm_id in (select app.farms_with('notes.write')));
-- التعديل والحذف لكاتبها أو المالك
create policy farm_notes_edit on public.farm_notes for update to authenticated using (farm_id in (select app.farms_with('notes.write')) and (created_by = (select auth.uid()) or farm_id in (select app.farms_with('members.manage')))) with check (farm_id in (select app.farms_with('notes.write')));
create policy farm_notes_remove on public.farm_notes for delete to authenticated using (farm_id in (select app.farms_with('notes.write')) and (created_by = (select auth.uid()) or farm_id in (select app.farms_with('members.manage'))));

revoke execute on function app.chat_gate(uuid, uuid), app.chat_sees(uuid, uuid, text), app.guard_chat_file(), app.guard_chat(), app.note_author(), app.drop_note_file() from public, anon, authenticated;
grant execute on function app.chat_sees(uuid, uuid, text) to authenticated;
revoke execute on function public.chat_heard(uuid, text[]), public.chat_answer(uuid, text, text) from public, anon;
grant execute on function public.chat_heard(uuid, text[]), public.chat_answer(uuid, text, text) to authenticated;

do $$ declare x text; begin
  select string_agg(c.relname, ', ') into x from pg_trigger t join pg_class c on c.oid = t.tgrelid where t.tgname = 'audit' and not exists (select 1 from app.audit_scopes s where s.table_name = c.relname);
  if x is not null then raise exception 'postcheck: جداول بدون نطاق في السجل: %', x; end if;
  select string_agg(relname, ', ') into x from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity;
  if x is not null then raise exception 'postcheck: جداول بدون RLS: %', x; end if;
end $$;
reset lock_timeout;
