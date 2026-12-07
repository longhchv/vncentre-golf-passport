-- Spec 36 (phần 2) · Nội dung trang golftre.vncentre.net lưu trong Golf Passport + trang quản trị.
--   - golftre_items: mọi mục của trang (giải đấu, gương mặt, danh bạ golfer, tin, video, nhà tài trợ, CLB, khoảnh khắc, BXH)
--     mỗi dòng = một thẻ, data jsonb giữ đúng cấu trúc trang đang dùng.
--   - Trang công khai đọc golftre_public() (anon). Sửa qua các hàm golftre_* (admin hoặc người có quyền "biên tập golftre").
--   - golftre_editors: quyền biên tập riêng trang golftre, admin Golf Passport cấp / thu lại. Không đụng user_roles.
--   - Kho ảnh công khai 'golftre' (ảnh VĐV, poster, logo); người biên tập tải lên từ trang quản trị.
--   - Lịch tự động (tin tức, BXH) ghi qua Edge Function golftre-bridge bằng khoá riêng (chỉ lưu mã băm ở đây).
-- Minh · 08/12/2026. Chỉ thêm. Chạy lại nhiều lần không lỗi, không xoá dữ liệu.

-------------------------------------------------------------------------------
-- 0. Bảng
-------------------------------------------------------------------------------
create table if not exists public.golftre_items (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('event', 'face', 'golfer', 'news', 'video', 'sponsor', 'club', 'gallery', 'ranking')),
  slug text check (slug is null or char_length(slug) between 1 and 300),
  data jsonb not null check (jsonb_typeof(data) = 'object' and pg_column_size(data) <= 60000),
  sort integer not null default 0,
  published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id) on delete set null
);
create unique index if not exists golftre_items_kind_slug on public.golftre_items (kind, slug) where slug is not null;
create index if not exists golftre_items_kind_sort on public.golftre_items (kind, sort, created_at);
alter table public.golftre_items enable row level security;   -- không policy: chỉ đọc/ghi qua hàm

create table if not exists public.golftre_editors (
  user_id uuid primary key references auth.users(id) on delete cascade,
  granted_by uuid references auth.users(id) on delete set null,
  granted_at timestamptz not null default now(),
  note text check (char_length(note) <= 300)
);
alter table public.golftre_editors enable row level security;

insert into public.app_settings (key, value, description_vi, description_en, is_public) values
  ('golftre.bridge_key_sha256', '"b7ca0e32ce6f85637b69460e16187465bdfb655dd2819aad7a750bca020506b2"',
   'golftre.vncentre.net: mã băm khoá của lịch tự động (Edge Function golftre-bridge)',
   'golftre.vncentre.net: hash of the scheduled-task key (golftre-bridge)', false)
on conflict do nothing;

-------------------------------------------------------------------------------
-- 1. Quyền
-------------------------------------------------------------------------------
create or replace function public.golftre_can_edit()
returns boolean language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (public.is_admin() or exists (select 1 from public.golftre_editors e where e.user_id = auth.uid()))
$$;

create or replace function public.golftre_log(p_action text, p_id uuid, p_before jsonb, p_after jsonb)
returns void language plpgsql volatile security definer set search_path = public as $$
begin
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, before, after)
  values ((select p.user_id from public.profiles p where p.user_id = auth.uid()), p_action, 'golftre_item', p_id, p_before, p_after);
exception when others then null;   -- nhật ký lỗi không chặn việc sửa
end $$;

-------------------------------------------------------------------------------
-- 2. Đọc công khai
-------------------------------------------------------------------------------
create or replace function public.golftre_public()
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(kind, items), '{}'::jsonb) from (
    select kind, jsonb_agg(data order by sort, created_at) items
    from public.golftre_items where published group by kind) k
$$;

-------------------------------------------------------------------------------
-- 3. Quản trị (admin / biên tập golftre)
-------------------------------------------------------------------------------
create or replace function public.golftre_me()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('can_edit', public.golftre_can_edit(), 'is_admin', auth.uid() is not null and public.is_admin(),
    'name', (select p.full_name from public.profiles p where p.user_id = auth.uid()))
$$;

create or replace function public.golftre_admin_all()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.golftre_can_edit() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', i.id, 'kind', i.kind, 'slug', i.slug, 'data', i.data, 'sort', i.sort,
      'published', i.published, 'updated_at', i.updated_at,
      'updated_by', (select p.full_name from public.profiles p where p.user_id = i.updated_by)) order by i.kind, i.sort, i.created_at)
    from public.golftre_items i), '[]'::jsonb);
end $$;

create or replace function public.golftre_save(p_id uuid, p_kind text, p_data jsonb, p_published boolean default true, p_sort integer default null, p_slug text default null)
returns uuid language plpgsql volatile security definer set search_path = public as $$
declare old public.golftre_items; v_id uuid;
begin
  if not public.golftre_can_edit() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_id is null then
    insert into public.golftre_items (kind, slug, data, published, sort, updated_by)
    values (p_kind, nullif(p_slug, ''), p_data, coalesce(p_published, true),
            coalesce(p_sort, (select coalesce(min(sort), 0) - 1 from public.golftre_items where kind = p_kind)), auth.uid())
    returning id into v_id;
    perform public.golftre_log('golftre.create', v_id, null, p_data);
  else
    select * into old from public.golftre_items where id = p_id for update;
    if old.id is null then raise exception 'not_found'; end if;
    update public.golftre_items set data = p_data, published = coalesce(p_published, published), sort = coalesce(p_sort, sort),
      slug = coalesce(nullif(p_slug, ''), slug), updated_at = now(), updated_by = auth.uid() where id = p_id;
    v_id := p_id;
    perform public.golftre_log('golftre.update', v_id, old.data, p_data);
  end if;
  return v_id;
end $$;

create or replace function public.golftre_delete(p_id uuid)
returns void language plpgsql volatile security definer set search_path = public as $$
declare old public.golftre_items;
begin
  if not public.golftre_can_edit() then raise exception 'forbidden' using errcode = '42501'; end if;
  delete from public.golftre_items where id = p_id returning * into old;
  perform public.golftre_log('golftre.delete', p_id, to_jsonb(old), null);
end $$;

create or replace function public.golftre_reorder(p_kind text, p_ids uuid[])
returns void language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.golftre_can_edit() then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.golftre_items i set sort = o.n, updated_at = now(), updated_by = auth.uid()
  from unnest(p_ids) with ordinality o(id, n) where i.id = o.id and i.kind = p_kind;
end $$;

-- Quyền biên tập: chỉ admin Golf Passport cấp / thu lại. Tìm tài khoản theo email hoặc SĐT đã đăng ký.
create or replace function public.golftre_editors_list()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('user_id', e.user_id, 'granted_at', e.granted_at, 'note', e.note,
      'name', (select p.full_name from public.profiles p where p.user_id = e.user_id),
      'email', (select case when public.is_hidden_email(u.email) then null else u.email end from auth.users u where u.id = e.user_id),
      'phone', (select u.phone from auth.users u where u.id = e.user_id)) order by e.granted_at)
    from public.golftre_editors e), '[]'::jsonb);
end $$;

create or replace function public.golftre_editor_grant(p_contact text, p_note text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_user uuid; c text := trim(coalesce(p_contact, '')); d text;
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if position('@' in c) > 0 then
    select id into v_user from auth.users where lower(email) = lower(c) limit 1;
  else
    d := regexp_replace(c, '\D', '', 'g');
    if d like '0%' then d := '84' || substr(d, 2); end if;
    select id into v_user from auth.users where phone = d or phone = '+' || d limit 1;
  end if;
  if v_user is null then return jsonb_build_object('error', 'not_found'); end if;
  insert into public.golftre_editors (user_id, granted_by, note) values (v_user, auth.uid(), p_note)
  on conflict (user_id) do update set note = coalesce(excluded.note, golftre_editors.note);
  perform public.golftre_log('golftre.editor_grant', v_user, null, jsonb_build_object('contact', c));
  return jsonb_build_object('ok', true, 'user_id', v_user);
end $$;

create or replace function public.golftre_editor_revoke(p_user uuid)
returns void language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  delete from public.golftre_editors where user_id = p_user;
  perform public.golftre_log('golftre.editor_revoke', p_user, null, null);
end $$;

-------------------------------------------------------------------------------
-- 4. Lịch tự động (Edge Function golftre-bridge, service_role)
-------------------------------------------------------------------------------
create or replace function public.golftre_bridge_check(p_key text)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(length(p_key) >= 32 and public.token_sha256(p_key) =
    (select value #>> '{}' from public.app_settings where key = 'golftre.bridge_key_sha256'), false)
$$;

-- p: { items: [{ kind, slug, data, sort?, published? }] } → thêm mới hoặc ghi đè theo (kind, slug)
create or replace function public.golftre_bridge_upsert(p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare it jsonb; n int := 0;
begin
  for it in select * from jsonb_array_elements(coalesce(p -> 'items', '[]')) loop
    if coalesce(it ->> 'slug', '') = '' then raise exception 'slug_required'; end if;
    insert into public.golftre_items (kind, slug, data, sort, published)
    values (it ->> 'kind', it ->> 'slug', it -> 'data',
            coalesce((it ->> 'sort')::int, (select coalesce(min(sort), 0) - 1 from public.golftre_items where kind = it ->> 'kind')),
            coalesce((it ->> 'published')::boolean, true))
    on conflict (kind, slug) where slug is not null do update
      set data = excluded.data, sort = case when it ? 'sort' then excluded.sort else golftre_items.sort end,
          published = case when it ? 'published' then excluded.published else golftre_items.published end, updated_at = now();
    n := n + 1;
  end loop;
  return jsonb_build_object('ok', true, 'count', n);
end $$;

create or replace function public.golftre_bridge_list(p_kind text)
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('slug', slug, 'data', data, 'sort', sort, 'published', published) order by sort, created_at), '[]')
  from public.golftre_items where kind = p_kind
$$;

-------------------------------------------------------------------------------
-- 5. Kho ảnh công khai 'golftre'
-------------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('golftre', 'golftre', true, 10485760, array['image/jpeg', 'image/png', 'image/webp', 'image/svg+xml', 'image/gif'])
on conflict (id) do nothing;

drop policy if exists "golftre: biên tập tải" on storage.objects;
create policy "golftre: biên tập tải" on storage.objects for insert to authenticated
  with check (bucket_id = 'golftre' and public.golftre_can_edit());
drop policy if exists "golftre: biên tập sửa" on storage.objects;
create policy "golftre: biên tập sửa" on storage.objects for update to authenticated
  using (bucket_id = 'golftre' and public.golftre_can_edit()) with check (bucket_id = 'golftre' and public.golftre_can_edit());
drop policy if exists "golftre: biên tập xoá" on storage.objects;
create policy "golftre: biên tập xoá" on storage.objects for delete to authenticated
  using (bucket_id = 'golftre' and public.golftre_can_edit());

-------------------------------------------------------------------------------
-- 6. Cấp quyền gọi hàm
-------------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array['public.golftre_can_edit()', 'public.golftre_log(text, uuid, jsonb, jsonb)', 'public.golftre_public()', 'public.golftre_me()',
      'public.golftre_admin_all()', 'public.golftre_save(uuid, text, jsonb, boolean, integer, text)', 'public.golftre_delete(uuid)',
      'public.golftre_reorder(text, uuid[])', 'public.golftre_editors_list()', 'public.golftre_editor_grant(text, text)',
      'public.golftre_editor_revoke(uuid)', 'public.golftre_bridge_check(text)', 'public.golftre_bridge_upsert(jsonb)',
      'public.golftre_bridge_list(text)'] loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
  execute 'grant execute on function public.golftre_public() to anon, authenticated';
  foreach f in array array['public.golftre_can_edit()', 'public.golftre_me()', 'public.golftre_admin_all()',
      'public.golftre_save(uuid, text, jsonb, boolean, integer, text)', 'public.golftre_delete(uuid)', 'public.golftre_reorder(text, uuid[])',
      'public.golftre_editors_list()', 'public.golftre_editor_grant(text, text)', 'public.golftre_editor_revoke(uuid)'] loop
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  foreach f in array array['public.golftre_bridge_check(text)', 'public.golftre_bridge_upsert(jsonb)', 'public.golftre_bridge_list(text)'] loop
    execute format('grant execute on function %s to service_role', f);
  end loop;
end $$;
