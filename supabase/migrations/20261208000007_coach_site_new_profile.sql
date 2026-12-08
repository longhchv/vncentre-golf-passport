-- coach.vncentre.net: HLV mới tự tạo hồ sơ + tải ảnh bằng lên trang (anh Long duyệt 08/12/2026)
--  * coach_site_applications: đơn tạo hồ sơ mới (thông tin công khai + thông tin chỉ admin xem)
--  * coach_site_certs: bằng HLV tải lên (ảnh bằng gốc riêng tư), VN Centre đối chiếu rồi đánh dấu đã xác minh
--  * kho ảnh: coach-site-photos (ảnh chân dung, công khai), coach-site-certs (ảnh bằng, chỉ chủ và admin xem)
--  * duyệt đơn → tạo luôn quyền chủ hồ sơ (coach_site_claims approved) để HLV tự cập nhật, góp bài như mọi HLV khác

create table if not exists public.coach_site_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  slug text not null check (slug ~ '^[a-z0-9][a-z0-9-]{1,79}$'),
  name text not null check (char_length(btrim(name)) between 2 and 80),
  province text check (char_length(province) <= 60),
  photo_path text check (photo_path is null or char_length(photo_path) <= 300),
  data jsonb not null default '{}'::jsonb check (jsonb_typeof(data) = 'object' and pg_column_size(data) <= 30000),
  private jsonb not null default '{}'::jsonb check (jsonb_typeof(private) = 'object' and pg_column_size(private) <= 4000),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected', 'withdrawn')),
  grp text check (grp is null or grp in ('pga', 'pga1', 'kor', 'cgi', 'spec')),
  published jsonb check (published is null or jsonb_typeof(published) = 'object'),
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  review_note text check (char_length(review_note) <= 1000),
  created_at timestamptz not null default now()
);
create unique index if not exists coach_site_apps_one_open on public.coach_site_applications (user_id) where status in ('pending', 'approved');
create unique index if not exists coach_site_apps_slug on public.coach_site_applications (slug) where status in ('pending', 'approved');
create index if not exists coach_site_apps_status on public.coach_site_applications (status, created_at);

create table if not exists public.coach_site_certs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  application_id uuid references public.coach_site_applications(id) on delete cascade,
  coach_slug text check (coach_slug is null or coach_slug ~ '^[a-z0-9][a-z0-9-]{1,79}$'),
  name text not null check (char_length(btrim(name)) between 2 and 200),
  issuer text check (char_length(issuer) <= 200),
  year text check (char_length(year) <= 20),
  file_path text not null check (char_length(file_path) <= 300),
  status text not null default 'pending' check (status in ('pending', 'verified', 'rejected', 'withdrawn')),
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  review_note text check (char_length(review_note) <= 1000),
  created_at timestamptz not null default now(),
  check (application_id is not null or coach_slug is not null)
);
create index if not exists coach_site_certs_user on public.coach_site_certs (user_id, created_at desc);
create index if not exists coach_site_certs_status on public.coach_site_certs (status, created_at);

alter table public.coach_site_applications enable row level security;
alter table public.coach_site_certs enable row level security;
drop policy if exists coach_site_apps_read on public.coach_site_applications;
create policy coach_site_apps_read on public.coach_site_applications for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
drop policy if exists coach_site_certs_read on public.coach_site_certs;
create policy coach_site_certs_read on public.coach_site_certs for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
revoke all on public.coach_site_applications, public.coach_site_certs from anon;
revoke insert, update, delete on public.coach_site_applications, public.coach_site_certs from authenticated;

-- Kho ảnh. Đường dẫn: {user_id}/{tên file}
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('coach-site-photos', 'coach-site-photos', true, 3145728, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('coach-site-certs', 'coach-site-certs', false, 8388608, array['image/jpeg', 'image/png', 'image/webp', 'application/pdf'])
on conflict (id) do nothing;

drop policy if exists "coach site photos: tải lên" on storage.objects;
create policy "coach site photos: tải lên" on storage.objects for insert to authenticated
  with check (bucket_id = 'coach-site-photos' and split_part(name, '/', 1) = auth.uid()::text);
drop policy if exists "coach site certs: tải lên" on storage.objects;
create policy "coach site certs: tải lên" on storage.objects for insert to authenticated
  with check (bucket_id = 'coach-site-certs' and split_part(name, '/', 1) = auth.uid()::text);
drop policy if exists "coach site certs: xem" on storage.objects;
create policy "coach site certs: xem" on storage.objects for select to authenticated
  using (bucket_id = 'coach-site-certs' and (split_part(name, '/', 1) = auth.uid()::text or public.is_admin()));
drop policy if exists "coach site: admin" on storage.objects;
create policy "coach site: admin" on storage.objects for all to authenticated
  using (bucket_id in ('coach-site-photos', 'coach-site-certs') and public.is_admin())
  with check (bucket_id in ('coach-site-photos', 'coach-site-certs') and public.is_admin());

create or replace function public.coach_site_path_ok(p text) returns boolean language sql immutable as $$
  select p ~ '^[0-9a-f-]{36}/[A-Za-z0-9._-]{1,120}$'
$$;

-- HLV gửi đơn tạo hồ sơ mới
create or replace function public.coach_site_apply(p_slug text, p_name text, p_province text, p_data jsonb,
  p_private jsonb, p_photo text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_id uuid; v_data jsonb; v_priv jsonb := '{}'::jsonb; k text;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_slug is null or p_slug !~ '^[a-z0-9][a-z0-9-]{1,79}$' then raise exception 'invalid_slug' using errcode = '22023'; end if;
  if p_name is null or char_length(btrim(p_name)) not between 2 and 80 then raise exception 'invalid_value: name' using errcode = '22023'; end if;
  if char_length(coalesce(p_province, '')) > 60 then raise exception 'too_long: province' using errcode = '22023'; end if;
  if (p_private -> 'consent') is distinct from 'true'::jsonb then raise exception 'missing_consent' using errcode = '22023'; end if;
  if char_length(coalesce(p_private ->> 'phone', '')) not between 6 and 40 then raise exception 'missing_phone' using errcode = '22023'; end if;
  for k in select jsonb_object_keys(coalesce(p_private, '{}'::jsonb)) loop
    if k not in ('phone', 'note', 'from_list', 'consent') then raise exception 'invalid_field: %', k using errcode = '22023'; end if;
    if k <> 'consent' then
      if char_length(p_private ->> k) > 500 then raise exception 'too_long: %', k using errcode = '22023'; end if;
      v_priv := v_priv || jsonb_build_object(k, btrim(p_private ->> k));
    end if;
  end loop;
  if p_photo is not null and (not public.coach_site_path_ok(p_photo) or split_part(p_photo, '/', 1) <> auth.uid()::text) then
    raise exception 'invalid_value: photo' using errcode = '22023';
  end if;
  if exists (select 1 from public.coach_site_claims where user_id = auth.uid() and status = 'approved') then
    raise exception 'already_owner' using errcode = '23505';
  end if;
  if exists (select 1 from public.coach_site_applications where user_id = auth.uid() and status in ('pending', 'approved')) then
    raise exception 'already_applied' using errcode = '23505';
  end if;
  if exists (select 1 from public.coach_site_applications where slug = p_slug and status in ('pending', 'approved'))
     or exists (select 1 from public.coach_site_claims where coach_slug = p_slug and status in ('pending', 'approved')) then
    raise exception 'slug_taken' using errcode = '23505';
  end if;
  v_data := case when coalesce(p_data, '{}'::jsonb) = '{}'::jsonb then '{}'::jsonb else public.coach_site_clean('profile', p_data) end;
  insert into public.coach_site_applications (user_id, slug, name, province, photo_path, data, private)
  values (auth.uid(), p_slug, btrim(p_name), nullif(btrim(coalesce(p_province, '')), ''), p_photo, v_data, v_priv)
  returning id into v_id;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'coach_site.apply', 'coach_site_application', v_id, jsonb_build_object('slug', p_slug, 'name', p_name));
  return jsonb_build_object('id', v_id, 'status', 'pending');
end $$;

create or replace function public.coach_site_app_withdraw(p_id uuid)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
begin
  update public.coach_site_applications set status = 'withdrawn' where id = p_id and user_id = auth.uid() and status = 'pending';
  if not found then raise exception 'not_pending' using errcode = '22023'; end if;
  return jsonb_build_object('id', p_id, 'status', 'withdrawn');
end $$;

-- HLV thêm bằng (kèm ảnh đã tải lên kho coach-site-certs): cho đơn đang chờ/đã duyệt của mình, hoặc hồ sơ mình là chủ
create or replace function public.coach_site_cert_add(p_name text, p_issuer text, p_year text, p_path text,
  p_application uuid default null, p_slug text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_id uuid;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_name is null or char_length(btrim(p_name)) not between 2 and 200 then raise exception 'invalid_value: name' using errcode = '22023'; end if;
  if char_length(coalesce(p_issuer, '')) > 200 or char_length(coalesce(p_year, '')) > 20 then raise exception 'too_long' using errcode = '22023'; end if;
  if p_path is null or not public.coach_site_path_ok(p_path) or split_part(p_path, '/', 1) <> auth.uid()::text then
    raise exception 'invalid_value: file' using errcode = '22023';
  end if;
  if p_application is null and p_slug is null then raise exception 'invalid_slug' using errcode = '22023'; end if;
  if p_application is not null and not exists (select 1 from public.coach_site_applications
       where id = p_application and user_id = auth.uid() and status in ('pending', 'approved')) then
    raise exception 'not_profile_owner' using errcode = '42501';
  end if;
  if p_slug is not null and not exists (select 1 from public.coach_site_claims
       where coach_slug = p_slug and user_id = auth.uid() and status = 'approved') then
    raise exception 'not_profile_owner' using errcode = '42501';
  end if;
  if (select count(*) from public.coach_site_certs where user_id = auth.uid() and status = 'pending') >= 20 then
    raise exception 'too_many_pending' using errcode = '54000';
  end if;
  insert into public.coach_site_certs (user_id, application_id, coach_slug, name, issuer, year, file_path)
  values (auth.uid(), p_application, p_slug, btrim(p_name), nullif(btrim(coalesce(p_issuer, '')), ''),
          nullif(btrim(coalesce(p_year, '')), ''), p_path)
  returning id into v_id;
  return jsonb_build_object('id', v_id, 'status', 'pending');
end $$;

create or replace function public.coach_site_cert_withdraw(p_id uuid)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
begin
  update public.coach_site_certs set status = 'withdrawn' where id = p_id and user_id = auth.uid() and status = 'pending';
  if not found then raise exception 'not_pending' using errcode = '22023'; end if;
  return jsonb_build_object('id', p_id, 'status', 'withdrawn');
end $$;

-- Thông tin của tôi: thêm đơn và bằng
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
                         order by p.created_at desc limit 50) t), '[]'::jsonb),
    'applications', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'slug', a.slug, 'name', a.name, 'status', a.status,
                          'review_note', a.review_note, 'created_at', a.created_at) order by a.created_at desc)
                        from public.coach_site_applications a where a.user_id = auth.uid()), '[]'::jsonb),
    'certs', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'issuer', c.issuer, 'year', c.year,
                          'status', c.status, 'coach_slug', c.coach_slug, 'application_id', c.application_id,
                          'review_note', c.review_note, 'created_at', c.created_at) order by c.created_at desc)
                        from public.coach_site_certs c where c.user_id = auth.uid() and c.status <> 'withdrawn'), '[]'::jsonb));
end $$;

-- Admin: hàng đợi đơn và bằng (kèm thông tin liên hệ, đường dẫn ảnh để xem qua link có hạn)
create or replace function public.coach_site_admin_apps(p_status text default 'pending')
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  return jsonb_build_object(
    'apps', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'slug', a.slug, 'name', a.name, 'province', a.province,
              'photo_path', a.photo_path, 'data', a.data, 'private', a.private, 'status', a.status, 'grp', a.grp,
              'review_note', a.review_note, 'created_at', a.created_at,
              'full_name', pr.full_name, 'email', pr.email, 'phone', pr.phone, 'student_code', sc.code) order by a.created_at)
            from public.coach_site_applications a
            left join public.profiles pr on pr.user_id = a.user_id
            left join lateral (
              select s.student_code code from public.student_guardians sg
              join public.guardians g on g.id = sg.guardian_id
              join public.students s on s.id = sg.student_id
              where g.user_id = a.user_id and g.deleted_at is null and sg.deleted_at is null and sg.relationship = 'self'
                and sg.status = 'active' and s.deleted_at is null and s.merged_into_student_id is null
              order by sg.linked_at nulls last, sg.created_at limit 1) sc on true
            where a.status = p_status), '[]'::jsonb),
    'certs', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'issuer', c.issuer, 'year', c.year,
              'file_path', c.file_path, 'status', c.status, 'review_note', c.review_note, 'created_at', c.created_at,
              'coach_slug', coalesce(c.coach_slug, a.slug), 'app_name', a.name, 'app_status', a.status,
              'full_name', pr.full_name, 'email', pr.email) order by c.created_at)
            from public.coach_site_certs c left join public.profiles pr on pr.user_id = c.user_id
            left join public.coach_site_applications a on a.id = c.application_id
            where c.status = case when p_status = 'approved' then 'verified' else p_status end), '[]'::jsonb));
end $$;

-- Admin duyệt đơn: chọn nhóm HLV, có thể sửa câu chữ; duyệt xong tạo quyền chủ hồ sơ
create or replace function public.coach_site_review_app(p_id uuid, p_approve boolean, p_grp text default null,
  p_published jsonb default null, p_note text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare a public.coach_site_applications; v_linked int := 0;
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into a from public.coach_site_applications where id = p_id for update;
  if a.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  if p_approve then
    if a.status <> 'pending' then raise exception 'not_pending' using errcode = '22023'; end if;
    if p_grp is null or p_grp not in ('pga', 'pga1', 'kor', 'cgi', 'spec') then raise exception 'invalid_value: grp' using errcode = '22023'; end if;
    if exists (select 1 from public.coach_site_claims where coach_slug = a.slug and status = 'approved') then
      raise exception 'already_claimed' using errcode = '23505';
    end if;
    update public.coach_site_applications
       set status = 'approved', grp = p_grp,
           published = case when coalesce(p_published, a.data) = '{}'::jsonb then '{}'::jsonb
                            else public.coach_site_clean('profile', coalesce(p_published, a.data)) end,
           reviewed_by = auth.uid(), reviewed_at = clock_timestamp(), review_note = nullif(btrim(coalesce(p_note, '')), '')
     where id = p_id returning * into a;
    update public.coach_site_claims set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(),
           review_note = 'Đã tạo hồ sơ mới' where user_id = a.user_id and status = 'pending';
    insert into public.coach_site_claims (user_id, coach_slug, status, note, reviewed_by, reviewed_at, review_note)
    values (a.user_id, a.slug, 'approved', 'Hồ sơ mới', auth.uid(), now(), 'Duyệt cùng đơn tạo hồ sơ');
    update public.coach_site_certs set coach_slug = a.slug where application_id = a.id and coach_slug is null;
    v_linked := public.coach_site_link_orphans(a.user_id);
  else
    if a.status not in ('pending', 'approved') then raise exception 'not_pending' using errcode = '22023'; end if;
    if a.status = 'approved' then
      update public.coach_site_claims set status = 'revoked', reviewed_by = auth.uid(), reviewed_at = now()
       where user_id = a.user_id and coach_slug = a.slug and status = 'approved';
    end if;
    update public.coach_site_applications set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = clock_timestamp(),
           review_note = nullif(btrim(coalesce(p_note, '')), '') where id = p_id returning * into a;
  end if;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'coach_site.review_app', 'coach_site_application', p_id,
          jsonb_build_object('status', a.status, 'slug', a.slug, 'grp', a.grp, 'linked_posts', v_linked));
  return jsonb_build_object('id', p_id, 'status', a.status, 'slug', a.slug);
end $$;

-- Admin đối chiếu bằng
create or replace function public.coach_site_review_cert(p_id uuid, p_verify boolean, p_note text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare c public.coach_site_certs;
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.coach_site_certs set status = case when p_verify then 'verified' else 'rejected' end,
         reviewed_by = auth.uid(), reviewed_at = clock_timestamp(), review_note = nullif(btrim(coalesce(p_note, '')), '')
   where id = p_id and status in ('pending', 'verified', 'rejected') returning * into c;
  if c.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'coach_site.review_cert', 'coach_site_cert', p_id, jsonb_build_object('status', c.status, 'name', c.name));
  return jsonb_build_object('id', p_id, 'status', c.status);
end $$;

-- Công khai: thêm hồ sơ mới đã duyệt và các bằng đã xác minh (không có số điện thoại, email, ảnh bằng)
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
              and (q.coach_slug is null or q.kind = 'thanks' or exists (select 1 from public.coach_site_claims c
                   where c.coach_slug = q.coach_slug and c.user_id = q.user_id and c.status = 'approved'))
            order by q.reviewed_at desc limit 600) p), '[]'::jsonb),
    'new_profiles', coalesce((
      select jsonb_agg(jsonb_build_object('slug', a.slug, 'name', a.name, 'province', a.province, 'grp', a.grp,
                                          'photo', a.photo_path, 'data', a.published, 'approved_at', a.reviewed_at)
                       order by a.reviewed_at)
      from public.coach_site_applications a
      where a.status = 'approved' and exists (select 1 from public.coach_site_claims c
              where c.coach_slug = a.slug and c.user_id = a.user_id and c.status = 'approved')), '[]'::jsonb),
    'certs', coalesce((
      select jsonb_agg(jsonb_build_object('coach_slug', coalesce(c.coach_slug, a.slug), 'name', c.name, 'issuer', c.issuer,
                                          'year', c.year, 'verified_at', c.reviewed_at) order by c.reviewed_at)
      from public.coach_site_certs c left join public.coach_site_applications a on a.id = c.application_id
      where c.status = 'verified' and coalesce(c.coach_slug, a.slug) is not null
        and exists (select 1 from public.coach_site_claims k where k.coach_slug = coalesce(c.coach_slug, a.slug)
                      and k.user_id = c.user_id and k.status = 'approved')), '[]'::jsonb))
$$;

revoke execute on function public.coach_site_apply(text, text, text, jsonb, jsonb, text), public.coach_site_app_withdraw(uuid),
  public.coach_site_cert_add(text, text, text, text, uuid, text), public.coach_site_cert_withdraw(uuid),
  public.coach_site_admin_apps(text), public.coach_site_review_app(uuid, boolean, text, jsonb, text),
  public.coach_site_review_cert(uuid, boolean, text) from public, anon;
grant execute on function public.coach_site_apply(text, text, text, jsonb, jsonb, text), public.coach_site_app_withdraw(uuid),
  public.coach_site_cert_add(text, text, text, text, uuid, text), public.coach_site_cert_withdraw(uuid),
  public.coach_site_admin_apps(text), public.coach_site_review_app(uuid, boolean, text, jsonb, text),
  public.coach_site_review_cert(uuid, boolean, text) to authenticated;
grant execute on function public.coach_site_public() to anon, authenticated;
