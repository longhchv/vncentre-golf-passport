-- Spec 34 (docs/spec/34-dang-nhap-khong-can-ma-vnc.md) · 01/12/2026 · Đăng nhập không cần nhớ mã VNC.
--   2.1 Tự nhận con theo email ĐÃ XÁC THỰC: my_guardian_claims() / my_guardian_claim(...)
--   2.2 Tìm lại hồ sơ của con bằng tên + năm sinh + SĐT → yêu cầu chờ duyệt (luồng step 11): find_child_by_phone(...)
--   2.3 Đường dẫn đăng nhập gửi qua Zalo /vao/<mã>: login_link_create (admin), league_login_link (league-bridge),
--       login_link_check / login_link_finish (Edge Function login-link, chỉ service_role)
--   2.4 "Đăng nhập bằng VN Centre": sso_check, sso_issue (trang /sso), sso_exchange (league-bridge), sso_consume_user (app Handicap)
-- Chỉ THÊM bảng, hàm, cài đặt và giá trị kind mới; không sửa hàm cũ.
-- Quyết định của anh Long (01/12/2026):
--   · Tài khoản tạo từ đường dẫn /vao khi phụ huynh chưa có tài khoản: email nội bộ ẩn (…@noemail.vncentre.net), mời thêm email thật
--     và xác nhận bằng mã 6 số. Không tin email ghi trong đơn khi chưa xác nhận.
--   · Một tài khoản chỉ gắn một dòng guardians (guardians_user_idx): nhận con = chuyển liên kết con (và đồng ý) sang dòng của tài khoản;
--     dòng cũ hết liên kết thì đánh dấu đã gộp (deleted_at), không xoá. Tài khoản chưa có dòng nào và nhận đủ các con của dòng đó → gắn user_id.
--   · Giữ nguyên hai chỗ tự nối cũ (auth-otp khi đăng ký bằng OTP; spec 33 trong auth_onboard).

-------------------------------------------------------------------------------
-- 0. Cài đặt, giá trị kind mới
-------------------------------------------------------------------------------
insert into public.app_settings (key, value, description_vi, description_en, is_public) values
  ('login_link.ttl_days', '7', 'Đường dẫn đăng nhập /vao/… (gửi qua Zalo) hết hạn sau số ngày này; dùng được một lần',
   'Login links (/vao/…) expire after this many days; single use', false),
  ('sso.apps', '{"league": ["league.vncentre.net"], "hdcp": ["hdcp.vncentre.net"]}',
   '"Đăng nhập bằng VN Centre": tên app → các tên miền được phép quay về (chỉ https). Thêm app mới ở đây',
   'Sign in with VN Centre: app name → allowed return hosts (https only)', false),
  ('find_child.phone_fail_per_day', '5', 'Tìm lại hồ sơ của con bằng SĐT: số lần thử không khớp tối đa mỗi tài khoản trong 24 giờ',
   'Find child by phone: max failed attempts per account per 24 hours', false),
  ('find_child.phone_fail_per_ip_hour', '20', 'Tìm lại hồ sơ của con bằng SĐT: số lần thử không khớp tối đa mỗi IP trong 1 giờ',
   'Find child by phone: max failed attempts per IP per hour', false)
on conflict do nothing;

alter table public.code_attempts drop constraint if exists code_attempts_kind_check;
alter table public.code_attempts add constraint code_attempts_kind_check
  check (kind in ('passport_lookup', 'identity', 'claim_lookup', 'class_code', 'league_lookup', 'child_phone_lookup', 'login_link'));

-- Email nội bộ ẩn của tài khoản tạo từ đường dẫn /vao (không phải email thật, không gửi thư tới)
create or replace function public.is_hidden_email(p_email text)
returns boolean language sql immutable as $$
  select coalesce(lower(p_email) like '%@noemail.vncentre.net', false)
$$;

-- Email đã xác thực của tài khoản đang đăng nhập (chữ thường, bỏ khoảng trắng); null nếu chưa xác thực / email ẩn
create or replace function public.auth_verified_email()
returns text language sql stable security definer set search_path = public as $$
  select lower(btrim(u.email)) from auth.users u
  where u.id = auth.uid() and u.email_confirmed_at is not null and coalesce(btrim(u.email), '') <> ''
    and not public.is_hidden_email(u.email)
$$;

-------------------------------------------------------------------------------
-- 2.1 Tự nhận con theo email đã xác thực
-------------------------------------------------------------------------------
create table if not exists public.guardian_claim_log (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(user_id) on delete cascade,
  student_id uuid not null references public.students(id),
  from_guardian_id uuid references public.guardians(id),
  to_guardian_id uuid references public.guardians(id),
  action text not null check (action in ('claim', 'dismiss')),
  email text,
  created_at timestamptz not null default now()
);
create index if not exists guardian_claim_log_user_idx on public.guardian_claim_log (user_id, student_id);
alter table public.guardian_claim_log enable row level security;
drop policy if exists guardian_claim_log_admin on public.guardian_claim_log;
create policy guardian_claim_log_admin on public.guardian_claim_log for select using (public.is_admin());

-- Các con có thể nhận: dòng phụ huynh chưa nối tài khoản, cùng email đã xác thực; bỏ con đã nối với tài khoản này,
-- con phụ huynh đã bấm "Không phải con tôi", hồ sơ người lớn của chính dòng đó (quan hệ self — spec 33 xử lý)
create or replace function public.guardian_claim_candidates()
returns table (student_id uuid, guardian_id uuid, link_id uuid, full_name text, birth_year int, source text, school text)
language sql stable security definer set search_path = public as $$
  select distinct on (s.id) s.id, g.id, sg.id, s.full_name,
         coalesce(s.birth_year, extract(year from s.date_of_birth)::int), sg.linked_via,
         (select coalesce(sc.short_name, sc.name) from public.schools sc where sc.id = s.current_school_id)
  from public.guardians g
  join public.student_guardians sg on sg.guardian_id = g.id and sg.deleted_at is null
    and sg.status in ('active', 'pending_confirmation') and sg.relationship <> 'self'
  join public.students s on s.id = sg.student_id and s.deleted_at is null and s.merged_into_student_id is null
  where public.auth_verified_email() is not null
    and g.user_id is null and g.deleted_at is null
    and lower(btrim(g.email)) = public.auth_verified_email()
    and not exists (select 1 from public.student_accounts a where a.user_id = auth.uid())
    and not exists (select 1 from public.student_guardians x join public.guardians mg on mg.id = x.guardian_id
                    where x.student_id = s.id and mg.user_id = auth.uid() and x.deleted_at is null and mg.deleted_at is null)
    and not exists (select 1 from public.guardian_claim_log l where l.user_id = auth.uid() and l.student_id = s.id and l.action = 'dismiss')
  order by s.id, g.created_at
$$;

-- Màn "Đây có phải các con của anh/chị?": tên viết tắt + năm sinh + nơi đăng ký
create or replace function public.my_guardian_claims()
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('student_id', c.student_id, 'name_masked', public.mask_name(c.full_name),
           'birth_year', c.birth_year, 'source', c.source, 'school', c.school) order by c.birth_year nulls last, c.full_name), '[]')
  from public.guardian_claim_candidates() c
$$;

-- Phụ huynh xác nhận: p_claim = các con nhận, p_dismiss = "không phải con tôi" (không hỏi lại)
create or replace function public.my_guardian_claim(p_claim uuid[], p_dismiss uuid[] default '{}')
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  v_email text := public.auth_verified_email();
  v_mine uuid;
  r record;
  v_claimed uuid[] := '{}';
  v_dismissed uuid[] := '{}';
  v_versions jsonb;
begin
  if auth.uid() is null then raise exception 'unauthorized' using errcode = '42501'; end if;
  if v_email is null then raise exception 'email_not_verified' using errcode = '42501'; end if;
  perform pg_advisory_xact_lock(hashtext('guardian_claim:' || auth.uid()::text));
  perform set_config('app.audit_reason', 'Phụ huynh tự nhận con theo email đã xác thực', true);
  v_mine := public.my_guardian_id();

  for r in select * from public.guardian_claim_candidates() c where c.student_id = any(coalesce(p_claim, '{}')) loop
    -- Có thể đã gắn dòng này ở vòng trước (gắn user_id) → con đã thuộc tài khoản
    if r.guardian_id = v_mine then
      v_claimed := v_claimed || r.student_id;
      insert into public.guardian_claim_log (user_id, student_id, from_guardian_id, to_guardian_id, action, email)
      values (auth.uid(), r.student_id, r.guardian_id, v_mine, 'claim', v_email);
      continue;
    end if;
    if v_mine is null then
      -- Chưa có dòng phụ huynh: nhận đủ các con của dòng này → gắn luôn tài khoản vào dòng đó
      if not exists (select 1 from public.student_guardians x where x.guardian_id = r.guardian_id and x.deleted_at is null
                     and x.relationship <> 'self' and not (x.student_id = any(p_claim))) then
        update public.guardians set user_id = auth.uid() where id = r.guardian_id;
        v_mine := r.guardian_id;
        v_claimed := v_claimed || r.student_id;
        insert into public.guardian_claim_log (user_id, student_id, from_guardian_id, to_guardian_id, action, email)
        values (auth.uid(), r.student_id, r.guardian_id, v_mine, 'claim', v_email);
        continue;
      end if;
      v_mine := public.ensure_my_guardian();
    end if;
    -- Chuyển liên kết con sang dòng của tài khoản; chép đồng ý (ảnh, bảng xếp hạng) đang hiệu lực
    update public.student_guardians set guardian_id = v_mine, updated_at = now() where id = r.link_id;
    insert into public.consents (guardian_id, student_id, type, version, granted, granted_at)
    select v_mine, c.student_id, c.type, c.version, c.granted, c.granted_at from public.consents c
    where c.guardian_id = r.guardian_id and c.student_id = r.student_id and c.revoked_at is null;
    update public.guardians set full_name = coalesce(full_name, (select full_name from public.guardians where id = r.guardian_id)),
                                phone = coalesce(phone, (select phone from public.guardians where id = r.guardian_id))
    where id = v_mine;
    -- Dòng cũ không còn liên kết nào → đánh dấu đã gộp (giữ dữ liệu)
    if not exists (select 1 from public.student_guardians x where x.guardian_id = r.guardian_id and x.deleted_at is null) then
      update public.guardians set deleted_at = now() where id = r.guardian_id;
    end if;
    update public.students set activated_at = coalesce(activated_at, now()) where id = r.student_id;
    v_claimed := v_claimed || r.student_id;
    insert into public.guardian_claim_log (user_id, student_id, from_guardian_id, to_guardian_id, action, email)
    values (auth.uid(), r.student_id, r.guardian_id, v_mine, 'claim', v_email);
  end loop;

  if array_length(v_claimed, 1) > 0 and v_mine is not null then
    -- Điều khoản, quyền riêng tư: phụ huynh vừa xác nhận trên app
    select value into v_versions from public.app_settings where key = 'legal.versions';
    insert into public.consents (guardian_id, student_id, type, version, granted)
    select v_mine, null, x.t, coalesce(v_versions ->> x.t, 'v0'), true from unnest(array['terms', 'privacy']) x(t)
    where not exists (select 1 from public.consents c where c.guardian_id = v_mine and c.student_id is null and c.type = x.t and c.revoked_at is null);
  end if;

  for r in select * from public.guardian_claim_candidates() c where c.student_id = any(coalesce(p_dismiss, '{}')) loop
    insert into public.guardian_claim_log (user_id, student_id, from_guardian_id, action, email)
    values (auth.uid(), r.student_id, r.guardian_id, 'dismiss', v_email);
    v_dismissed := v_dismissed || r.student_id;
  end loop;

  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after, ip)
  values (auth.uid(), 'guardian.claim_by_email', 'guardian', v_mine,
          jsonb_build_object('email', v_email, 'claimed', to_jsonb(v_claimed), 'dismissed', to_jsonb(v_dismissed)),
          (select case when public.client_ip() ~ '^[0-9a-fA-F:.]+$' then public.client_ip()::inet end));
  return jsonb_build_object('claimed', coalesce(array_length(v_claimed, 1), 0), 'dismissed', coalesce(array_length(v_dismissed, 1), 0));
end $$;

-------------------------------------------------------------------------------
-- 2.2 Tìm lại hồ sơ của con: tên + năm sinh + SĐT đã đăng ký → yêu cầu chờ admin duyệt (luồng step 11)
-- Khớp hay không cũng KHÔNG trả thông tin con; chỉ "đang chờ duyệt" / "không tìm thấy" / "tạm khoá".
-------------------------------------------------------------------------------
create or replace function public.find_child_by_phone(p_data jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  v_name text := regexp_replace(btrim(coalesce(p_data ->> 'child_name', '')), '\s+', ' ', 'g');
  v_year int;
  v_phone text;
  v_rel text := nullif(p_data ->> 'relationship', '');
  v_cons jsonb := coalesce(p_data -> 'consents', '{}');
  v_ip text := coalesce(public.client_ip(), 'unknown');
  v_fail_user int;
  v_fail_ip int;
  v_max_user int := public.setting_int('find_child.phone_fail_per_day', 5);
  v_max_ip int := public.setting_int('find_child.phone_fail_per_ip_hour', 20);
  v_matches uuid[];
  v_guardian uuid;
  v_student uuid;
begin
  if auth.uid() is null then raise exception 'unauthorized' using errcode = '42501'; end if;
  if v_name = '' then raise exception 'child_name_required' using errcode = '22023'; end if;
  begin
    v_year := nullif(btrim(coalesce(p_data ->> 'birth_year', '')), '')::int;
  exception when others then v_year := null;
  end;
  if v_year is null or v_year < 1920 or v_year > extract(year from now())::int then raise exception 'birth_year_invalid' using errcode = '22023'; end if;
  begin
    v_phone := public.league_norm_phone(p_data ->> 'phone');
  exception when others then v_phone := null;
  end;
  if v_phone is null then raise exception 'invalid_phone' using errcode = '22023'; end if;
  if v_rel is null or v_rel not in ('father', 'mother', 'guardian', 'other') then raise exception 'relationship_required' using errcode = '22023'; end if;
  if coalesce((v_cons ->> 'terms')::boolean, false) is not true or coalesce((v_cons ->> 'privacy')::boolean, false) is not true then
    raise exception 'consent_required' using errcode = '22023';
  end if;

  -- Giới hạn lần thử không khớp theo tài khoản (24 giờ) và theo IP (1 giờ), giống league_lookup
  select count(*) into v_fail_user from public.code_attempts
  where kind = 'child_phone_lookup' and user_id = auth.uid() and not success and created_at > now() - interval '1 day';
  select count(*) into v_fail_ip from public.code_attempts
  where kind = 'child_phone_lookup' and ip = v_ip and not success and created_at > now() - interval '1 hour';
  if v_fail_user >= v_max_user or v_fail_ip >= v_max_ip then return jsonb_build_object('result', 'locked'); end if;
  if (select count(*) from public.link_requests where requester_user_id = auth.uid() and status = 'pending')
     >= public.setting_int('link_request.max_pending_per_account', 5) then
    raise exception 'too_many_requests' using errcode = '22023';
  end if;

  select array_agg(distinct s.id) into v_matches
  from public.students s
  join public.student_guardians sg on sg.student_id = s.id and sg.deleted_at is null
  join public.guardians g on g.id = sg.guardian_id and g.deleted_at is null and g.phone = v_phone
  where s.deleted_at is null and s.merged_into_student_id is null
    and s.full_name_normalized = public.normalize_name(v_name)
    and coalesce(s.birth_year, extract(year from s.date_of_birth)::int) = v_year;

  insert into public.code_attempts (kind, code, ip, user_id, success)
  values ('child_phone_lookup', right(v_phone, 4), v_ip, auth.uid(), v_matches is not null);
  if v_matches is null then
    return jsonb_build_object('result', 'not_found', 'remaining', greatest(0, v_max_user - v_fail_user - 1));
  end if;

  v_student := case when array_length(v_matches, 1) = 1 then v_matches[1] end;
  if v_student is not null and public.is_guardian_of(v_student, true) then
    return jsonb_build_object('result', 'already_linked');
  end if;
  v_guardian := public.ensure_my_guardian();
  if not exists (select 1 from public.link_requests r where r.requester_user_id = auth.uid() and r.status = 'pending'
                 and r.payload ->> 'source' = 'phone_lookup' and r.student_id is not distinct from v_student
                 and r.submitted_child_name = v_name) then
    insert into public.link_requests (requester_user_id, requester_guardian_id, student_id, submitted_child_name, method, payload)
    values (auth.uid(), v_guardian, v_student, v_name, 'manual_review',
            jsonb_build_object('source', 'phone_lookup', 'phone', v_phone, 'birth_year', v_year, 'relationship', v_rel,
                               'consents', v_cons, 'candidates', to_jsonb(v_matches)));
    insert into public.notifications (user_id, type, title_vi, title_en, body_vi, body_en, link, channels_sent)
    values (auth.uid(), 'link_request_pending', 'Đang chờ VN Centre xác nhận', 'Waiting for VN Centre to confirm',
            'VN Centre sẽ kiểm tra và nối anh/chị với hồ sơ của con. Anh/chị sẽ nhận thông báo khi xong.',
            'VN Centre will check and link you to your child''s record. You will be notified when it is done.', '/app', '["in_app"]');
  end if;
  return jsonb_build_object('result', 'pending');
end $$;

-------------------------------------------------------------------------------
-- 2.3 Đường dẫn đăng nhập /vao/<mã> (gửi qua Zalo). Mã chỉ lưu dạng băm; dùng 1 lần; hết hạn sau login_link.ttl_days.
-- Trang /vao không tự dùng mã: phải bấm nút (Zalo/Messenger mở trước đường dẫn để làm ô xem trước — bài học PR #56).
-------------------------------------------------------------------------------
create table if not exists public.login_links (
  id uuid primary key default gen_random_uuid(),
  token_hash text not null unique,
  student_id uuid not null references public.students(id),
  guardian_id uuid not null references public.guardians(id),
  source text not null check (source in ('admin', 'league')),
  created_by uuid references public.profiles(user_id) on delete set null,
  expires_at timestamptz not null,
  used_at timestamptz,
  used_user_id uuid references public.profiles(user_id) on delete set null,
  created_at timestamptz not null default now()
);
alter table public.login_links enable row level security;
drop policy if exists login_links_admin on public.login_links;
create policy login_links_admin on public.login_links for select using (public.is_admin());

create or replace function public.token_sha256(p text)
returns text language sql immutable as $$
  select encode(extensions.digest(coalesce(p, ''), 'sha256'), 'hex')
$$;

create or replace function public.login_link_make(p_student uuid, p_source text, p_actor uuid)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  v_student uuid := public.league_current_student(p_student);
  s public.students;
  g public.guardians;
  v_token text := translate(encode(extensions.gen_random_bytes(24), 'base64'), '+/=', '-_');
  v_exp timestamptz := now() + make_interval(days => public.setting_int('login_link.ttl_days', 7));
  v_base text := coalesce((select value #>> '{}' from public.app_settings where key = 'app.public_base_url'), 'https://app.vncentre.net');
  v_url text;
begin
  select * into s from public.students where id = v_student and deleted_at is null;
  if s.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  -- Người nhận đường dẫn: phụ huynh chính đang liên kết (ưu tiên đã có tài khoản)
  select g2.* into g from public.student_guardians sg join public.guardians g2 on g2.id = sg.guardian_id
  where sg.student_id = s.id and sg.deleted_at is null and g2.deleted_at is null and sg.status in ('active', 'pending_confirmation')
  order by sg.is_primary desc, (g2.user_id is not null) desc, sg.linked_at nulls last, sg.created_at
  limit 1;
  if g.id is null then raise exception 'no_guardian' using errcode = 'P0002'; end if;
  insert into public.login_links (token_hash, student_id, guardian_id, source, created_by, expires_at)
  values (public.token_sha256(v_token), s.id, g.id, p_source, p_actor, v_exp);
  v_url := rtrim(v_base, '/') || '/vao/' || v_token;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (p_actor, 'login_link.create', 'student', s.id, jsonb_build_object('source', p_source, 'guardian_id', g.id, 'expires_at', v_exp));
  return jsonb_build_object('url', v_url, 'expires_at', v_exp, 'student_code', s.student_code, 'child_name', s.full_name,
    'guardian_name', g.full_name, 'guardian_phone', g.phone,
    'message_vi', 'VN Centre gửi anh/chị đường dẫn vào hồ sơ golf của ' || s.full_name || ': ' || v_url
                  || E'\nBấm đường dẫn, rồi bấm "Vào hồ sơ của con". Đường dẫn dùng được 1 lần, trong '
                  || public.setting_int('login_link.ttl_days', 7) || ' ngày. Lần sau anh/chị đăng nhập bằng email tại app.vncentre.net, không cần nhớ mã.');
end $$;

-- Admin / HLV trưởng: nút "Tạo đường dẫn đăng nhập" trên hồ sơ học viên
create or replace function public.login_link_create(p_student uuid)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.is_center_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return public.login_link_make(p_student, 'admin', auth.uid());
end $$;

-- league-bridge { action: 'login_link', vnc } (màn Đăng ký của BTC app giải)
create or replace function public.league_login_link(p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_student uuid := public.vnc_student_id(p ->> 'vnc');
begin
  if v_student is null then return jsonb_build_object('error', 'not_found'); end if;
  begin
    return public.login_link_make(v_student, 'league', null);
  exception when sqlstate 'P0002' then
    return jsonb_build_object('error', sqlerrm);
  end;
end $$;

-- Edge Function login-link: kiểm tra mã (chưa đánh dấu dùng)
create or replace function public.login_link_check(p_token text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare l public.login_links; g public.guardians;
begin
  select * into l from public.login_links where token_hash = public.token_sha256(p_token);
  if l.id is null then return jsonb_build_object('error', 'invalid'); end if;
  if l.used_at is not null then return jsonb_build_object('error', 'used'); end if;
  if l.expires_at < now() then return jsonb_build_object('error', 'expired'); end if;
  select * into g from public.guardians where id = l.guardian_id;
  if g.id is null or g.deleted_at is not null then
    -- Dòng phụ huynh đã được gộp vào tài khoản (2.1): dùng tài khoản đang giữ liên kết con
    select g2.* into g from public.student_guardians sg join public.guardians g2 on g2.id = sg.guardian_id
    where sg.student_id = l.student_id and sg.deleted_at is null and g2.deleted_at is null and g2.user_id is not null
    order by sg.is_primary desc limit 1;
    if g.id is null then return jsonb_build_object('error', 'invalid'); end if;
  end if;
  return jsonb_build_object('link_id', l.id, 'guardian_id', g.id, 'user_id', g.user_id, 'full_name', g.full_name, 'student_id', l.student_id);
end $$;

-- Edge Function login-link: đánh dấu đã dùng (một lần, chống bấm hai nơi cùng lúc) và gắn tài khoản vào dòng phụ huynh nếu chưa có
create or replace function public.login_link_finish(p_link uuid, p_guardian uuid, p_user uuid)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_id uuid;
begin
  update public.login_links set used_at = now(), used_user_id = p_user
  where id = p_link and used_at is null and expires_at >= now() returning id into v_id;
  if v_id is null then return jsonb_build_object('error', 'used'); end if;
  perform set_config('app.audit_reason', 'Đăng nhập bằng đường dẫn /vao', true);
  update public.guardians set user_id = p_user
  where id = p_guardian and user_id is null
    and not exists (select 1 from public.guardians x where x.user_id = p_user and x.deleted_at is null);
  if not exists (select 1 from public.guardians where id = p_guardian and user_id = p_user) then
    return jsonb_build_object('error', 'guardian_conflict');
  end if;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (p_user, 'login_link.use', 'guardian', p_guardian, jsonb_build_object('link_id', p_link));
  return jsonb_build_object('ok', true);
end $$;

-------------------------------------------------------------------------------
-- 2.4 "Đăng nhập bằng VN Centre": app.vncentre.net/sso?app=<tên>&return=<địa chỉ> → quay về return kèm ?code=<mã đổi một lần>
-------------------------------------------------------------------------------
create table if not exists public.sso_codes (
  code_hash text primary key,
  user_id uuid not null references public.profiles(user_id) on delete cascade,
  app text not null,
  return_url text not null,
  expires_at timestamptz not null,
  used_at timestamptz,
  created_at timestamptz not null default now()
);
alter table public.sso_codes enable row level security;

-- return phải là https và tên miền đúng danh sách của app (sso.apps)
create or replace function public.sso_check(p_app text, p_return text)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(
    length(coalesce(p_return, '')) <= 1000
    and p_return ~ '^https://[^/?#@:\s]+(:443)?([/?#]|$)'
    and lower(substring(p_return from '^https://([^/?#@:\s]+)')) in (
      select lower(h) from public.app_settings st, jsonb_array_elements_text(st.value -> p_app) h where st.key = 'sso.apps'),
    false)
$$;

create or replace function public.sso_issue(p_app text, p_return text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  v_code text := translate(encode(extensions.gen_random_bytes(24), 'base64'), '+/=', '-_');
  v_base text := split_part(p_return, '#', 1);
  v_frag text := nullif(substr(p_return, length(v_base) + 1), '');
begin
  if auth.uid() is null then raise exception 'unauthorized' using errcode = '42501'; end if;
  if not public.sso_check(p_app, p_return) then raise exception 'return_not_allowed' using errcode = '42501'; end if;
  insert into public.sso_codes (code_hash, user_id, app, return_url, expires_at)
  values (public.token_sha256(v_code), auth.uid(), p_app, p_return, now() + interval '2 minutes');
  return jsonb_build_object('redirect', v_base || case when position('?' in v_base) > 0 then '&' else '?' end || 'code=' || v_code || coalesce(v_frag, ''));
end $$;

-- Dùng mã đổi (một lần, trong 2 phút, đúng app) → tài khoản
create or replace function public.sso_consume_user(p_code text, p_app text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare c public.sso_codes;
begin
  select * into c from public.sso_codes where code_hash = public.token_sha256(p_code) for update;
  if c.code_hash is null or c.app is distinct from p_app then return jsonb_build_object('error', 'invalid_code'); end if;
  if c.used_at is not null then return jsonb_build_object('error', 'code_used'); end if;
  if c.expires_at < now() then return jsonb_build_object('error', 'code_expired'); end if;
  update public.sso_codes set used_at = now() where code_hash = c.code_hash;
  return jsonb_build_object('user_id', c.user_id);
end $$;

-- league-bridge { action: 'sso_exchange', code } → phụ huynh và các con
create or replace function public.sso_exchange(p_code text, p_app text default 'league')
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  r jsonb := public.sso_consume_user(p_code, p_app);
  v_user uuid;
  v_base text := coalesce((select value #>> '{}' from public.app_settings where key = 'app.public_base_url'), 'https://app.vncentre.net');
begin
  if r ? 'error' then return r; end if;
  v_user := (r ->> 'user_id')::uuid;
  return jsonb_build_object(
    'guardian_name', coalesce((select g.full_name from public.guardians g where g.user_id = v_user and g.deleted_at is null limit 1),
                              (select p.full_name from public.profiles p where p.user_id = v_user)),
    'email', (select case when u.email_confirmed_at is not null and not public.is_hidden_email(u.email) then lower(u.email) end
              from auth.users u where u.id = v_user),
    'children', coalesce((select jsonb_agg(jsonb_build_object('vnc', s.student_code, 'name', s.full_name,
                    'birth_year', coalesce(s.birth_year, extract(year from s.date_of_birth)::int),
                    'school', (select coalesce(sc.short_name, sc.name) from public.schools sc where sc.id = s.current_school_id),
                    'passport_url', (select rtrim(v_base, '/') || '/p/' || p.passport_code from public.league_student_passport(s.id) p
                                     where p.passport_code is not null))
                  order by s.birth_year nulls last, s.full_name)
       from public.guardians g
       join public.student_guardians sg on sg.guardian_id = g.id and sg.deleted_at is null and sg.status = 'active' and sg.relationship <> 'self'
       join public.students s on s.id = sg.student_id and s.deleted_at is null and s.merged_into_student_id is null
       where g.user_id = v_user and g.deleted_at is null), '[]'));
end $$;

-------------------------------------------------------------------------------
-- Quyền
-------------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array['public.auth_verified_email()', 'public.guardian_claim_candidates()', 'public.login_link_make(uuid, text, uuid)',
                           'public.league_login_link(jsonb)', 'public.login_link_check(text)', 'public.login_link_finish(uuid, uuid, uuid)',
                           'public.sso_consume_user(text, text)', 'public.sso_exchange(text, text)'] loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
  foreach f in array array['public.league_login_link(jsonb)', 'public.login_link_check(text)', 'public.login_link_finish(uuid, uuid, uuid)',
                           'public.sso_consume_user(text, text)', 'public.sso_exchange(text, text)'] loop
    execute format('grant execute on function %s to service_role', f);
  end loop;
  foreach f in array array['public.my_guardian_claims()', 'public.my_guardian_claim(uuid[], uuid[])', 'public.find_child_by_phone(jsonb)',
                           'public.login_link_create(uuid)', 'public.sso_issue(text, text)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  revoke execute on function public.sso_check(text, text) from public;
  grant execute on function public.sso_check(text, text) to anon, authenticated;
end $$;
