-- Spec 38 · cgi.vncentre.net: link đăng ký riêng cho giáo viên học khoá CGI ở trường (không công khai trên trang).
--   1. Thầy cô mở link riêng (cgi.vncentre.net/giao-vien/?k=<mã mời>), đăng ký / đăng nhập Golf Passport → có mã VNC.
--   2. Điền form (thông tin form khoá chính + trường, tổ chuyên môn, chủ nhiệm lớp, CCCD không bắt buộc) → cgi_teacher_regs.
--   3. Khu "Tài khoản của tôi": mã VNC, app pe.vncentre.net, tài liệu hỗ trợ (hiện ngay khi đăng ký), chứng nhận khi được cấp.
-- Mã mời chỉ lưu dạng băm SHA-256 (kho mã công khai không lộ mã). Danh sách tài liệu nằm trong app_settings (không công khai),
-- chỉ trả về cho tài khoản đã đăng ký.

-------------------------------------------------------------------------------
-- 0. Cài đặt
-------------------------------------------------------------------------------
insert into public.app_settings (key, value, description_vi, description_en, is_public) values
  ('cgi_teacher.invites',
   '[{"hash": "f09d71897e01bc37a64c3539ab6257f16e25729998ac0dac5ab038eaa7149f71", "course": "cgi05", "label": "CGI 05 · 19–20/12/2026 · Trường Tiểu học Kim Liên A, Hà Nội", "active": true}]',
   'cgi.vncentre.net: mã mời đăng ký giáo viên (băm SHA-256), khoá học, nhãn, còn dùng hay không',
   'cgi.vncentre.net: teacher invite codes (SHA-256 hashes), course, label, active', false),
  ('cgi_teacher.files',
   '[
     {"group": "Tài liệu khoá học", "title": "CGI Support Pack – tài liệu học viên", "kind": "PDF", "url": "https://drive.google.com/file/d/1Dy12vsVUEC1dTLgekXv4nivSoVqE1NIf/view", "dl": "https://drive.google.com/uc?export=download&id=1Dy12vsVUEC1dTLgekXv4nivSoVqE1NIf"},
     {"group": "Tài liệu khoá học", "title": "CGI Digital Toolkit", "kind": "PDF", "url": "https://drive.google.com/file/d/1CV2ww5nPhE4BZaLpOlgj-xjvMtywAt1S/view", "dl": "https://drive.google.com/uc?export=download&id=1CV2ww5nPhE4BZaLpOlgj-xjvMtywAt1S"},
     {"group": "Trò chơi", "title": "6 Golf Activities Game", "kind": "Thư mục", "url": "https://drive.google.com/drive/folders/12LRu8HqMVEJ9eYLRKw_5NeUcjKLuUZKr"},
     {"group": "Trò chơi", "title": "Putting Games", "kind": "Thư mục", "url": "https://drive.google.com/drive/folders/1aRWs8ompNO7k4ecLdz2SNNAX0EfUXL-q"},
     {"group": "Giáo trình Golf học đường", "title": "Tổng quan giáo trình", "kind": "PDF", "url": "https://drive.google.com/file/d/1k8MnZrPQooYm1Om9Cps7Dj9IA_gUjS_N/view", "dl": "https://drive.google.com/uc?export=download&id=1k8MnZrPQooYm1Om9Cps7Dj9IA_gUjS_N"},
     {"group": "Giáo trình Golf học đường", "title": "Chi tiết tiết 1", "kind": "PDF", "url": "https://drive.google.com/file/d/1MjIgQf2t5rQtFhmApy0kouzqAAIgMmoS/view", "dl": "https://drive.google.com/uc?export=download&id=1MjIgQf2t5rQtFhmApy0kouzqAAIgMmoS"},
     {"group": "Giáo trình Golf học đường", "title": "Chi tiết tiết 2", "kind": "PDF", "url": "https://drive.google.com/file/d/1yX5GsBi19W6gEtUBsjecQTxvtYodAw4c/view", "dl": "https://drive.google.com/uc?export=download&id=1yX5GsBi19W6gEtUBsjecQTxvtYodAw4c"},
     {"group": "Giáo trình Golf học đường", "title": "Chi tiết tiết 3", "kind": "PDF", "url": "https://drive.google.com/file/d/1i3-Q7zC_JbJUNOcv6JBQo3eNstkisNgl/view", "dl": "https://drive.google.com/uc?export=download&id=1i3-Q7zC_JbJUNOcv6JBQo3eNstkisNgl"},
     {"group": "Giáo trình Golf học đường", "title": "Chi tiết tiết 4", "kind": "PDF", "url": "https://drive.google.com/file/d/1znnbpvJs58zFR3OJh-B_lI_yu6YotyM2/view", "dl": "https://drive.google.com/uc?export=download&id=1znnbpvJs58zFR3OJh-B_lI_yu6YotyM2"},
     {"group": "Giáo trình Golf học đường", "title": "Chi tiết tiết 5", "kind": "PDF", "url": "https://drive.google.com/file/d/1BPXzeH1iHZrMudbk9oRZ9do5daHVB85H/view", "dl": "https://drive.google.com/uc?export=download&id=1BPXzeH1iHZrMudbk9oRZ9do5daHVB85H"},
     {"group": "Giáo trình Golf học đường", "title": "Chi tiết tiết 6", "kind": "PDF", "url": "https://drive.google.com/file/d/12u4Eu5DBuH8Fg4QT6BiV0mlCOnzOBSWb/view", "dl": "https://drive.google.com/uc?export=download&id=12u4Eu5DBuH8Fg4QT6BiV0mlCOnzOBSWb"}
   ]',
   'cgi.vncentre.net: tài liệu cho giáo viên đã đăng ký (nhóm, tên, loại, link xem, link tải)',
   'cgi.vncentre.net: materials for registered teachers', false)
on conflict do nothing;

-------------------------------------------------------------------------------
-- 1. Bảng
-------------------------------------------------------------------------------
create table if not exists public.cgi_teacher_regs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  course text not null check (course ~ '^[a-z0-9-]{2,40}$'),
  full_name text not null check (char_length(full_name) between 2 and 100),
  gender text not null check (gender in ('nam', 'nu')),
  birth_year int check (birth_year between 1920 and 2015),
  phone text not null check (char_length(phone) between 6 and 30),
  email text not null check (char_length(email) between 5 and 200),
  address text not null check (char_length(address) between 2 and 300),
  school text not null check (char_length(school) between 2 and 200),
  department text not null check (char_length(department) between 1 and 200),
  homeroom text check (char_length(homeroom) <= 100),
  id_number text check (char_length(id_number) <= 30),
  photo_consent boolean not null,
  status text not null default 'registered' check (status in ('registered', 'certified', 'cancelled')),
  cert_url text check (cert_url is null or cert_url ~ '^https://'),
  cert_issued_at date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, course)
);
create index if not exists cgi_teacher_regs_course on public.cgi_teacher_regs (course, created_at);

alter table public.cgi_teacher_regs enable row level security;
drop policy if exists cgi_teacher_regs_read on public.cgi_teacher_regs;
create policy cgi_teacher_regs_read on public.cgi_teacher_regs for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
revoke insert, update, delete on public.cgi_teacher_regs from anon, authenticated;
revoke all on public.cgi_teacher_regs from anon;

-------------------------------------------------------------------------------
-- 2. Hàm
-------------------------------------------------------------------------------
-- Tìm lời mời theo mã (so sánh bản băm); trả về null nếu sai hoặc đã khoá
create or replace function public.cgi_teacher_invite(p_code text)
returns jsonb language sql stable security definer set search_path = public as $$
  select x from public.app_settings s, jsonb_array_elements(s.value) x
  where s.key = 'cgi_teacher.invites'
    and x ->> 'hash' = encode(extensions.digest(coalesce(p_code, ''), 'sha256'), 'hex')
    and coalesce((x ->> 'active')::boolean, false)
  limit 1
$$;

-- Trang /giao-vien/ kiểm tra link trước khi mời đăng nhập (ai cũng gọi được, chỉ trả nhãn khoá học)
create or replace function public.cgi_teacher_check(p_code text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare inv jsonb := public.cgi_teacher_invite(p_code);
begin
  if inv is null then return jsonb_build_object('ok', false); end if;
  return jsonb_build_object('ok', true, 'course', inv ->> 'course', 'label', inv ->> 'label');
end $$;

create or replace function public.cgi_teacher_register(p_code text, p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  inv jsonb := public.cgi_teacher_invite(p_code);
  t text := btrim(coalesce(p ->> 'full_name', ''));
  v_by int;
  id jsonb;
  r public.cgi_teacher_regs;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  if inv is null then raise exception 'invite_invalid' using errcode = '22023'; end if;
  if jsonb_typeof(p) <> 'object' or pg_column_size(p) > 8000 then raise exception 'payload_invalid' using errcode = '22023'; end if;
  begin v_by := nullif(p ->> 'birth_year', '')::int; exception when others then raise exception 'birth_year_invalid' using errcode = '22023'; end;
  if coalesce((p ->> 'photo_consent')::boolean, null) is null then raise exception 'consent_required' using errcode = '22023'; end if;

  -- Chưa có mã VNC thì cấp luôn (tài khoản người lớn), dùng đúng bước Chào mừng của Golf Passport
  id := public.auth_my_identity();
  if coalesce(id ->> 'student_code', '') = '' and not coalesce((id ->> 'is_student_account')::boolean, false) then
    perform public.auth_onboard(t, v_by, 'adult');
  end if;

  insert into public.cgi_teacher_regs as g (user_id, course, full_name, gender, birth_year, phone, email, address, school,
                                           department, homeroom, id_number, photo_consent)
  values (auth.uid(), inv ->> 'course', t, p ->> 'gender', v_by, btrim(p ->> 'phone'), lower(btrim(p ->> 'email')),
          btrim(p ->> 'address'), btrim(p ->> 'school'), btrim(p ->> 'department'),
          nullif(btrim(coalesce(p ->> 'homeroom', '')), ''), nullif(btrim(coalesce(p ->> 'id_number', '')), ''),
          (p ->> 'photo_consent')::boolean)
  on conflict (user_id, course) do update set
    full_name = excluded.full_name, gender = excluded.gender, birth_year = excluded.birth_year, phone = excluded.phone,
    email = excluded.email, address = excluded.address, school = excluded.school, department = excluded.department,
    homeroom = excluded.homeroom, id_number = excluded.id_number, photo_consent = excluded.photo_consent, updated_at = now()
  returning * into r;

  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'cgi_teacher.register', 'cgi_teacher_reg', r.id, jsonb_build_object('course', r.course));
  return public.cgi_teacher_me();
end $$;

-- Khu "Tài khoản của tôi": mã VNC, các lần đăng ký, chứng nhận, tài liệu (chỉ khi đã đăng ký ít nhất một khoá)
create or replace function public.cgi_teacher_me()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare id jsonb; regs jsonb;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  id := public.auth_my_identity();
  select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'course', g.course, 'full_name', g.full_name, 'gender', g.gender,
           'birth_year', g.birth_year, 'phone', g.phone, 'email', g.email, 'address', g.address, 'school', g.school,
           'department', g.department, 'homeroom', g.homeroom, 'id_number', g.id_number, 'photo_consent', g.photo_consent,
           'status', g.status, 'cert_url', g.cert_url, 'cert_issued_at', g.cert_issued_at, 'created_at', g.created_at)
           order by g.created_at desc), '[]'::jsonb)
    into regs from public.cgi_teacher_regs g where g.user_id = auth.uid() and g.status <> 'cancelled';
  return jsonb_build_object(
    'full_name', id ->> 'full_name', 'student_code', id ->> 'student_code', 'email', id ->> 'email',
    'is_admin', public.is_admin(), 'regs', regs,
    'files', case when jsonb_array_length(regs) > 0
                  then coalesce((select value from public.app_settings where key = 'cgi_teacher.files'), '[]'::jsonb)
                  else '[]'::jsonb end);
end $$;

-- Quản trị: danh sách đăng ký theo khoá, gắn chứng nhận (link ảnh/PDF), huỷ
create or replace function public.cgi_teacher_admin_list(p_course text default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(g) || jsonb_build_object('student_code',
            (select s.student_code from public.student_guardians sg join public.guardians gu on gu.id = sg.guardian_id
               join public.students s on s.id = sg.student_id
             where gu.user_id = g.user_id and sg.relationship = 'self' and sg.deleted_at is null limit 1))
          order by g.course, g.full_name)
     from public.cgi_teacher_regs g where p_course is null or g.course = p_course), '[]'::jsonb);
end $$;

create or replace function public.cgi_teacher_admin_set(p_id uuid, p_status text, p_cert_url text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs;
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_status not in ('registered', 'certified', 'cancelled') then raise exception 'status_invalid' using errcode = '22023'; end if;
  update public.cgi_teacher_regs set status = p_status,
         cert_url = case when p_status = 'certified' then nullif(btrim(coalesce(p_cert_url, '')), '') else cert_url end,
         cert_issued_at = case when p_status = 'certified' then coalesce(cert_issued_at, current_date) else cert_issued_at end,
         updated_at = now()
   where id = p_id returning * into r;
  if r.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'cgi_teacher.admin_set', 'cgi_teacher_reg', r.id, jsonb_build_object('status', r.status));
  return to_jsonb(r);
end $$;

do $$
declare f text;
begin
  foreach f in array array['public.cgi_teacher_invite(text)', 'public.cgi_teacher_check(text)', 'public.cgi_teacher_register(text, jsonb)',
                           'public.cgi_teacher_me()', 'public.cgi_teacher_admin_list(text)',
                           'public.cgi_teacher_admin_set(uuid, text, text)'] loop
    execute format('revoke execute on function %s from public, anon', f);
  end loop;
  foreach f in array array['public.cgi_teacher_register(text, jsonb)', 'public.cgi_teacher_me()',
                           'public.cgi_teacher_admin_list(text)', 'public.cgi_teacher_admin_set(uuid, text, text)',
                           'public.cgi_teacher_check(text)'] loop
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  grant execute on function public.cgi_teacher_check(text) to anon;
end $$;
