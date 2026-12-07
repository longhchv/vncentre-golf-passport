-- Spec 35 bổ sung · coach.vncentre.net: câu chuyện học viên (HLV gửi) và lời cảm ơn (học viên / phụ huynh gửi).
--   story:  HLV là chủ hồ sơ gửi câu chuyện "trước và sau" của học viên, bắt buộc xác nhận đã có đồng ý (consent = true)
--   thanks: tài khoản bất kỳ gửi lời cảm ơn cho một HLV (không chấm sao); không tự cảm ơn hồ sơ của mình
-- Cả hai chỉ hiện công khai sau khi VN Centre duyệt, như các loại bài khác.

alter table public.coach_site_posts drop constraint if exists coach_site_posts_kind_check;
alter table public.coach_site_posts add constraint coach_site_posts_kind_check
  check (kind in ('profile', 'tip', 'lesson', 'event', 'story', 'thanks'));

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
    when 'story' then '{"title":150,"student":150,"before":300,"after":300,"duration":100,"body":3000,"video":300,"consent":0}'::jsonb
    when 'thanks' then '{"message":1500,"from_label":120,"relation":60}'::jsonb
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
  if p_kind in ('tip', 'lesson', 'event', 'story') and (not out ? 'title' or (p_kind <> 'event' and not out ? 'body')) then
    raise exception 'missing_title_or_body' using errcode = '22023';
  end if;
  -- Câu chuyện học viên: HLV xác nhận đã có đồng ý của học viên / phụ huynh
  if p_kind = 'story' and (out -> 'consent') is distinct from 'true'::jsonb then
    raise exception 'missing_consent' using errcode = '22023';
  end if;
  if p_kind = 'thanks' and not out ? 'message' then raise exception 'missing_message' using errcode = '22023'; end if;
  if out = '{}'::jsonb then raise exception 'empty_payload' using errcode = '22023'; end if;
  return out;
end $$;

create or replace function public.coach_site_submit(p_kind text, p_slug text, p_payload jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_id uuid; v_max int; v_clean jsonb;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  p_slug := nullif(lower(btrim(coalesce(p_slug, ''))), '');
  v_clean := public.coach_site_clean(p_kind, p_payload);
  -- Cập nhật hồ sơ: phải là chủ hồ sơ đã được duyệt. Mẹo/bài/sự kiện: nếu ghi tên hồ sơ thì cũng phải là chủ.
  -- Lời cảm ơn: học viên / phụ huynh gửi cho một HLV (không cần là chủ hồ sơ, không tự cảm ơn mình)
  if p_kind = 'thanks' then
    if p_slug is null then raise exception 'invalid_slug' using errcode = '22023'; end if;
    if public.coach_site_owns(p_slug) then raise exception 'own_profile' using errcode = '42501'; end if;
  elsif (p_kind = 'profile' or p_kind = 'story' or p_slug is not null) and not public.coach_site_owns(coalesce(p_slug, '')) then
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
            order by q.reviewed_at desc limit 600) p), '[]'::jsonb))
$$;

-- Duyệt: lời cảm ơn không cần người gửi là chủ hồ sơ
create or replace function public.coach_site_review_post(p_id uuid, p_approve boolean, p_published jsonb default null, p_note text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare p public.coach_site_posts;
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into p from public.coach_site_posts where id = p_id for update;
  if p.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  if p_approve and p.status <> 'pending' then raise exception 'not_pending' using errcode = '22023'; end if;
  if not p_approve and p.status not in ('pending', 'approved') then raise exception 'not_pending' using errcode = '22023'; end if;
  if p_approve and p.coach_slug is not null and p.kind <> 'thanks' and not exists (select 1 from public.coach_site_claims c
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
                 'owner_ok', p.coach_slug is null or p.kind = 'thanks' or exists (select 1 from public.coach_site_claims c
                              where c.user_id = p.user_id and c.coach_slug = p.coach_slug and c.status = 'approved'))
                 order by p.created_at)
               from public.coach_site_posts p left join public.profiles pr on pr.user_id = p.user_id
               where p.status = p_status), '[]'::jsonb));
end $$;
