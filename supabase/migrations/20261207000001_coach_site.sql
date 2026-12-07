-- Spec 35 · coach.vncentre.net (Vietnam Golf Coach) dùng chung đăng nhập Golf Passport.
--   1. "Đăng nhập bằng VN Centre" cho app coach (sso.apps) — phiên riêng qua login-link { action: 'sso_session', app: 'coach' }
--   2. HLV xin nhận hồ sơ của mình trên trang (coach_site_claims) → VN Centre duyệt
--   3. HLV gửi cập nhật hồ sơ, mẹo, bài học, lớp/sự kiện (coach_site_posts) → VN Centre duyệt rồi mới hiện công khai
--   4. Trang công khai đọc phần đã duyệt qua coach_site_public() (anon), không lộ tài khoản, email, SĐT của người gửi
-- Ảnh và bản chụp chứng chỉ: đợt này chưa tải lên ở đây, HLV gửi qua Zalo/Hotline VN Centre.


-------------------------------------------------------------------------------
-- 0. Cài đặt
-------------------------------------------------------------------------------
update public.app_settings
   set value = value || '{"coach": ["coach.vncentre.net"]}'::jsonb
 where key = 'sso.apps' and not (value ? 'coach');

insert into public.app_settings (key, value, description_vi, description_en, is_public) values
  ('coach_site.pending_posts_max', '20', 'coach.vncentre.net: số bài/cập nhật đang chờ duyệt tối đa mỗi tài khoản',
   'coach.vncentre.net: max pending submissions per account', false),
  ('coach_site.pending_claims_max', '3', 'coach.vncentre.net: số yêu cầu nhận hồ sơ đang chờ tối đa mỗi tài khoản',
   'coach.vncentre.net: max pending profile claims per account', false)
on conflict do nothing;

-------------------------------------------------------------------------------
-- 1. Bảng
-------------------------------------------------------------------------------
create table if not exists public.coach_site_claims (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  coach_slug text not null check (coach_slug ~ '^[a-z0-9][a-z0-9-]{1,79}$'),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected', 'revoked')),
  note text check (char_length(note) <= 1000),
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  review_note text check (char_length(review_note) <= 1000),
  created_at timestamptz not null default now()
);
-- Mỗi hồ sơ trên trang chỉ một tài khoản được duyệt; một tài khoản không xin trùng một hồ sơ
create unique index if not exists coach_site_claims_one_owner on public.coach_site_claims (coach_slug) where status = 'approved';
create unique index if not exists coach_site_claims_no_dup on public.coach_site_claims (user_id, coach_slug) where status in ('pending', 'approved');
create index if not exists coach_site_claims_status on public.coach_site_claims (status, created_at);

create table if not exists public.coach_site_posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  coach_slug text check (coach_slug ~ '^[a-z0-9][a-z0-9-]{1,79}$'),
  kind text not null check (kind in ('profile', 'tip', 'lesson', 'event')),
  payload jsonb not null check (jsonb_typeof(payload) = 'object' and pg_column_size(payload) <= 40000),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected', 'withdrawn')),
  published jsonb check (published is null or (jsonb_typeof(published) = 'object' and pg_column_size(published) <= 40000)),
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  review_note text check (char_length(review_note) <= 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists coach_site_posts_user on public.coach_site_posts (user_id, created_at desc);
create index if not exists coach_site_posts_status on public.coach_site_posts (status, kind, reviewed_at desc);

alter table public.coach_site_claims enable row level security;
alter table public.coach_site_posts enable row level security;

-- Đọc trực tiếp: chính chủ và admin. Ghi chỉ qua các hàm bên dưới.
drop policy if exists coach_site_claims_read on public.coach_site_claims;
create policy coach_site_claims_read on public.coach_site_claims for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
drop policy if exists coach_site_posts_read on public.coach_site_posts;
create policy coach_site_posts_read on public.coach_site_posts for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
revoke insert, update, delete on public.coach_site_claims, public.coach_site_posts from anon, authenticated;
revoke all on public.coach_site_claims, public.coach_site_posts from anon;

-------------------------------------------------------------------------------
-- 2. Kiểm tra nội dung gửi lên
-------------------------------------------------------------------------------
-- Chỉ nhận các trường đã định, mọi giá trị là chuỗi (hoặc mảng chuỗi / true-false ở vài trường), có giới hạn độ dài.
create or replace function public.coach_site_clean(p_kind text, p jsonb)
returns jsonb language plpgsql immutable set search_path = public as $$
declare
  k text; v jsonb; out jsonb := '{}'::jsonb; lim int;
  allowed jsonb := case p_kind
    when 'profile' then '{"intro":2000,"fee":300,"schedule":500,"place":300,"area":200,"langs":200,"specialties":500,
                          "online":0,"zalo":30,"facebook":300,"website":300,"email":120,"achievements":2000,
                          "certs_new":1500,"other":2000}'::jsonb
    when 'tip' then '{"title":150,"group":40,"level":40,"body":6000,"video":300}'::jsonb
    when 'lesson' then '{"title":150,"audience":200,"duration":100,"body":6000,"video":300}'::jsonb
    when 'event' then '{"title":150,"date":100,"place":300,"province":60,"fee":200,"audience":200,"body":3000,"register":300}'::jsonb
  end;
begin
  if allowed is null then raise exception 'invalid_kind' using errcode = '22023'; end if;
  if p is null or jsonb_typeof(p) <> 'object' then raise exception 'invalid_payload' using errcode = '22023'; end if;
  for k, v in select * from jsonb_each(p) loop
    if not allowed ? k then raise exception 'invalid_field: %', k using errcode = '22023'; end if;
    lim := (allowed ->> k)::int;
    if lim = 0 then
      if jsonb_typeof(v) <> 'boolean' then raise exception 'invalid_value: %', k using errcode = '22023'; end if;
      out := out || jsonb_build_object(k, v);
    elsif jsonb_typeof(v) = 'string' then
      if char_length(v #>> '{}') > lim then raise exception 'too_long: %', k using errcode = '22023'; end if;
      if btrim(v #>> '{}') <> '' then out := out || jsonb_build_object(k, btrim(v #>> '{}')); end if;
    elsif jsonb_typeof(v) <> 'null' then
      raise exception 'invalid_value: %', k using errcode = '22023';
    end if;
  end loop;
  -- Đường dẫn phải là https
  foreach k in array array['facebook', 'website', 'video', 'register'] loop
    if out ? k and (out ->> k) !~* '^https://[^\s<>"]+$' then raise exception 'invalid_url: %', k using errcode = '22023'; end if;
  end loop;
  if out ? 'zalo' and (out ->> 'zalo') !~ '^[0-9+ .]{8,20}$' then raise exception 'invalid_value: zalo' using errcode = '22023'; end if;
  if out ? 'email' and (out ->> 'email') !~ '^[^\s@]+@[^\s@]+\.[^\s@]{2,}$' then raise exception 'invalid_value: email' using errcode = '22023'; end if;
  if p_kind <> 'profile' and (not out ? 'title' or (p_kind <> 'event' and not out ? 'body')) then
    raise exception 'missing_title_or_body' using errcode = '22023';
  end if;
  if out = '{}'::jsonb then raise exception 'empty_payload' using errcode = '22023'; end if;
  return out;
end $$;

create or replace function public.coach_site_owns(p_slug text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.coach_site_claims c
                 where c.user_id = auth.uid() and c.coach_slug = p_slug and c.status = 'approved')
$$;

-------------------------------------------------------------------------------
-- 3. Hàm cho HLV (đã đăng nhập)
-------------------------------------------------------------------------------
-- Trang "Hồ sơ của tôi" trên coach.vncentre.net
create or replace function public.coach_site_me()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare id jsonb;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  id := public.auth_my_identity();
  return jsonb_build_object(
    'full_name', id ->> 'full_name',
    'student_code', id ->> 'student_code',
    'is_admin', public.is_admin(),
    'claims', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'coach_slug', c.coach_slug, 'status', c.status,
                          'review_note', c.review_note, 'created_at', c.created_at) order by c.created_at desc)
                        from public.coach_site_claims c where c.user_id = auth.uid()), '[]'::jsonb),
    'posts', coalesce((select jsonb_agg(x order by x ->> 'created_at' desc) from (
                         select jsonb_build_object('id', p.id, 'kind', p.kind, 'coach_slug', p.coach_slug, 'status', p.status,
                           'payload', p.payload, 'review_note', p.review_note, 'created_at', p.created_at) x
                         from public.coach_site_posts p where p.user_id = auth.uid()
                         order by p.created_at desc limit 50) t), '[]'::jsonb));
end $$;

create or replace function public.coach_site_claim(p_slug text, p_note text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_id uuid; v_max int;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  p_slug := lower(btrim(coalesce(p_slug, '')));
  if p_slug !~ '^[a-z0-9][a-z0-9-]{1,79}$' then raise exception 'invalid_slug' using errcode = '22023'; end if;
  if char_length(coalesce(p_note, '')) > 1000 then raise exception 'too_long: note' using errcode = '22023'; end if;
  if exists (select 1 from public.coach_site_claims where coach_slug = p_slug and status = 'approved' and user_id <> auth.uid()) then
    raise exception 'already_claimed' using errcode = '23505';
  end if;
  select id into v_id from public.coach_site_claims
   where user_id = auth.uid() and coach_slug = p_slug and status in ('pending', 'approved');
  if v_id is not null then return jsonb_build_object('id', v_id, 'already', true); end if;
  v_max := coalesce((select (value #>> '{}')::int from public.app_settings where key = 'coach_site.pending_claims_max'), 3);
  if (select count(*) from public.coach_site_claims where user_id = auth.uid() and status = 'pending') >= v_max then
    raise exception 'too_many_pending' using errcode = '54000';
  end if;
  insert into public.coach_site_claims (user_id, coach_slug, note) values (auth.uid(), p_slug, nullif(btrim(p_note), ''))
  returning id into v_id;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'coach_site.claim', 'coach_site_claim', v_id, jsonb_build_object('coach_slug', p_slug));
  return jsonb_build_object('id', v_id, 'status', 'pending');
end $$;

create or replace function public.coach_site_submit(p_kind text, p_slug text, p_payload jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_id uuid; v_max int; v_clean jsonb;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  p_slug := nullif(lower(btrim(coalesce(p_slug, ''))), '');
  v_clean := public.coach_site_clean(p_kind, p_payload);
  -- Cập nhật hồ sơ: phải là chủ hồ sơ đã được duyệt. Mẹo/bài/sự kiện: nếu ghi tên hồ sơ thì cũng phải là chủ.
  if (p_kind = 'profile' or p_slug is not null) and not public.coach_site_owns(coalesce(p_slug, '')) then
    raise exception 'not_profile_owner' using errcode = '42501';
  end if;
  v_max := coalesce((select (value #>> '{}')::int from public.app_settings where key = 'coach_site.pending_posts_max'), 20);
  if (select count(*) from public.coach_site_posts where user_id = auth.uid() and status = 'pending') >= v_max then
    raise exception 'too_many_pending' using errcode = '54000';
  end if;
  insert into public.coach_site_posts (user_id, coach_slug, kind, payload) values (auth.uid(), p_slug, p_kind, v_clean)
  returning id into v_id;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'coach_site.submit', 'coach_site_post', v_id, jsonb_build_object('kind', p_kind, 'coach_slug', p_slug));
  return jsonb_build_object('id', v_id, 'status', 'pending');
end $$;

create or replace function public.coach_site_withdraw(p_id uuid)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.coach_site_posts set status = 'withdrawn', updated_at = now()
   where id = p_id and user_id = auth.uid() and status = 'pending';
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  return jsonb_build_object('id', p_id, 'status', 'withdrawn');
end $$;

-------------------------------------------------------------------------------
-- 4. Hàm cho VN Centre (admin)
-------------------------------------------------------------------------------
create or replace function public.coach_site_admin_queue(p_status text default 'pending')
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  return jsonb_build_object(
    'claims', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'coach_slug', c.coach_slug, 'status', c.status,
                 'note', c.note, 'created_at', c.created_at, 'review_note', c.review_note,
                 'full_name', pr.full_name, 'email', pr.email, 'phone', pr.phone, 'student_code', sc.code,
                 'other_owner', (select o.user_id is not null from public.coach_site_claims o
                                  where o.coach_slug = c.coach_slug and o.status = 'approved' and o.id <> c.id))
                 order by c.created_at)
               from public.coach_site_claims c
               left join public.profiles pr on pr.user_id = c.user_id
               left join lateral (
                 select s.student_code code from public.student_guardians sg
                 join public.guardians g on g.id = sg.guardian_id
                 join public.students s on s.id = sg.student_id
                 where g.user_id = c.user_id and g.deleted_at is null and sg.deleted_at is null and sg.relationship = 'self'
                   and sg.status = 'active' and s.deleted_at is null and s.merged_into_student_id is null
                 order by sg.linked_at nulls last, sg.created_at limit 1) sc on true
               where c.status = p_status), '[]'::jsonb),
    'posts', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'kind', p.kind, 'coach_slug', p.coach_slug,
                 'status', p.status, 'payload', p.payload, 'published', p.published, 'created_at', p.created_at,
                 'review_note', p.review_note, 'full_name', pr.full_name,
                 'owner_ok', p.coach_slug is null or exists (select 1 from public.coach_site_claims c
                              where c.user_id = p.user_id and c.coach_slug = p.coach_slug and c.status = 'approved'))
                 order by p.created_at)
               from public.coach_site_posts p left join public.profiles pr on pr.user_id = p.user_id
               where p.status = p_status), '[]'::jsonb));
end $$;

create or replace function public.coach_site_review_claim(p_id uuid, p_approve boolean, p_note text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare c public.coach_site_claims;
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into c from public.coach_site_claims where id = p_id for update;
  if c.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  if p_approve and c.status <> 'pending' then raise exception 'not_pending' using errcode = '22023'; end if;
  if not p_approve and c.status not in ('pending', 'approved') then raise exception 'not_pending' using errcode = '22023'; end if;
  if p_approve and exists (select 1 from public.coach_site_claims where coach_slug = c.coach_slug and status = 'approved') then
    raise exception 'already_claimed' using errcode = '23505';
  end if;
  update public.coach_site_claims
     set status = case when p_approve then 'approved' when c.status = 'approved' then 'revoked' else 'rejected' end,
         reviewed_by = auth.uid(), reviewed_at = now(), review_note = nullif(btrim(coalesce(p_note, '')), '')
   where id = p_id returning * into c;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'coach_site.review_claim', 'coach_site_claim', p_id,
          jsonb_build_object('status', c.status, 'coach_slug', c.coach_slug, 'note', c.review_note));
  return jsonb_build_object('id', p_id, 'status', c.status);
end $$;

-- p_published: nội dung VN Centre đã biên tập để đăng (bỏ trống = đăng nguyên nội dung HLV gửi)
create or replace function public.coach_site_review_post(p_id uuid, p_approve boolean, p_published jsonb default null, p_note text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare p public.coach_site_posts;
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into p from public.coach_site_posts where id = p_id for update;
  if p.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  if p_approve and p.status <> 'pending' then raise exception 'not_pending' using errcode = '22023'; end if;
  if not p_approve and p.status not in ('pending', 'approved') then raise exception 'not_pending' using errcode = '22023'; end if;
  if p_approve and p.coach_slug is not null and not exists (select 1 from public.coach_site_claims c
       where c.user_id = p.user_id and c.coach_slug = p.coach_slug and c.status = 'approved') then
    raise exception 'not_profile_owner' using errcode = '42501';
  end if;
  update public.coach_site_posts
     set status = case when p_approve then 'approved' else 'rejected' end,
         published = case when p_approve then public.coach_site_clean(p.kind, coalesce(p_published, p.payload)) else null end,
         reviewed_by = auth.uid(), reviewed_at = clock_timestamp(), updated_at = now(),
         review_note = nullif(btrim(coalesce(p_note, '')), '')
   where id = p_id returning * into p;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'coach_site.review_post', 'coach_site_post', p_id,
          jsonb_build_object('status', p.status, 'kind', p.kind, 'coach_slug', p.coach_slug, 'note', p.review_note));
  return jsonb_build_object('id', p_id, 'status', p.status);
end $$;

-------------------------------------------------------------------------------
-- 5. Công khai: phần đã duyệt (trang coach.vncentre.net đọc khi tải)
-------------------------------------------------------------------------------
-- profiles: mỗi hồ sơ gộp các cập nhật đã duyệt theo thứ tự (bản sau ghi đè trường trùng), chỉ của chủ hồ sơ hiện tại.
-- posts: mẹo, bài học, lớp/sự kiện đã duyệt (bài ghi tên hồ sơ chỉ hiện khi người gửi vẫn là chủ hồ sơ). Không trả user_id, email, SĐT của tài khoản gửi.
create or replace function public.coach_site_public()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'profiles', coalesce((
      select jsonb_object_agg(slug, jsonb_build_object('data', data, 'updated_at', upd)) from (
        select p.coach_slug slug, max(p.reviewed_at) upd,
               (select coalesce(jsonb_object_agg(e.key, e.value), '{}'::jsonb) from (
                  select distinct on (kv.key) kv.key, kv.value from public.coach_site_posts q, jsonb_each(q.published) kv
                  where q.coach_slug = p.coach_slug and q.kind = 'profile' and q.status = 'approved' and q.user_id = c.user_id
                  order by kv.key, q.reviewed_at desc) e) data
        from public.coach_site_posts p
        join public.coach_site_claims c on c.coach_slug = p.coach_slug and c.status = 'approved' and c.user_id = p.user_id
        where p.kind = 'profile' and p.status = 'approved'
        group by p.coach_slug, c.user_id) t), '{}'::jsonb),
    'posts', coalesce((
      select jsonb_agg(jsonb_build_object('id', p.id, 'kind', p.kind, 'coach_slug', p.coach_slug, 'data', p.published,
                                          'approved_at', p.reviewed_at) order by p.reviewed_at desc)
      from (select * from public.coach_site_posts q where q.kind <> 'profile' and q.status = 'approved'
              and (q.coach_slug is null or exists (select 1 from public.coach_site_claims c
                   where c.coach_slug = q.coach_slug and c.user_id = q.user_id and c.status = 'approved'))
            order by q.reviewed_at desc limit 300) p), '[]'::jsonb))
$$;

-------------------------------------------------------------------------------
-- 6. Quyền gọi hàm
-------------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array['public.coach_site_clean(text, jsonb)', 'public.coach_site_owns(text)', 'public.coach_site_me()',
                           'public.coach_site_claim(text, text)', 'public.coach_site_submit(text, text, jsonb)',
                           'public.coach_site_withdraw(uuid)', 'public.coach_site_admin_queue(text)',
                           'public.coach_site_review_claim(uuid, boolean, text)',
                           'public.coach_site_review_post(uuid, boolean, jsonb, text)', 'public.coach_site_public()'] loop
    execute format('revoke execute on function %s from public, anon', f);
  end loop;
  foreach f in array array['public.coach_site_me()', 'public.coach_site_claim(text, text)',
                           'public.coach_site_submit(text, text, jsonb)', 'public.coach_site_withdraw(uuid)',
                           'public.coach_site_admin_queue(text)', 'public.coach_site_review_claim(uuid, boolean, text)',
                           'public.coach_site_review_post(uuid, boolean, jsonb, text)', 'public.coach_site_public()'] loop
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  grant execute on function public.coach_site_public() to anon;
end $$;

