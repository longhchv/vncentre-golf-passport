-- Suất miễn phí (FOC) cho các trường, khoá CGI 05: mỗi trường một mã, gắn số suất.
--   Mã dễ nhớ = tên trường viết liền không dấu (KIMLIENA, PHUONGMAI…); nhập kiểu nào cũng được (thường/hoa, có cách).
--   Một link đăng ký chung; thầy cô nhập mã của trường khi đăng ký. Còn suất → "Miễn phí – đã xác nhận";
--   hết suất → "Danh sách chờ" để quản trị duyệt. Quản trị xem mỗi mã đã dùng bao nhiêu suất.
create table if not exists public.cgi_foc_codes (
  code       text primary key check (code ~ '^[A-Z0-9-]{3,40}$'),
  course     text not null,
  school     text not null,
  seats      int  not null check (seats between 0 and 500),
  contact    text not null default '',
  active     boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.cgi_foc_codes enable row level security;
revoke all on public.cgi_foc_codes from anon, authenticated;

alter table public.cgi_teacher_regs add column if not exists foc_code text references public.cgi_foc_codes (code);
alter table public.cgi_teacher_regs add column if not exists foc_status text check (foc_status in ('granted', 'waitlist', 'denied'));

insert into public.cgi_foc_codes (code, course, school, seats, contact) values
  ('KIMLIENA', 'cgi05', 'TH Kim Liên A', 10, 'Đầu mối Kim Liên A'),
  ('PHUONGMAI', 'cgi05', 'TH Phương Mai', 3, 'Đầu mối Phương Mai'),
  ('VANMIEU', 'cgi05', 'TH Văn Miếu – Quốc Tử Giám', 5, 'Đầu mối chung (Tô Vĩnh Diện)'),
  ('KHUONGTHUONG', 'cgi05', 'TH Khương Thượng', 5, 'Đầu mối chung (Tô Vĩnh Diện)'),
  ('KIMLIEN', 'cgi05', 'TH Kim Liên', 5, 'Đầu mối chung (Tô Vĩnh Diện)'),
  ('TOVINHDIEN', 'cgi05', 'TH Tô Vĩnh Diện', 2, 'Đầu mối chung (Tô Vĩnh Diện)')
on conflict (code) do nothing;

-- Thầy cô nhập / đổi / bỏ mã suất miễn phí cho lần đăng ký của mình (khoá của mã phải trùng khoá đăng ký).
create or replace function public.cgi_teacher_use_foc(p_course text, p_code text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs; f public.cgi_foc_codes; v_used int; v_code text := upper(regexp_replace(extensions.unaccent(translate(coalesce(p_code, ''), 'đĐ', 'dD')), '[^A-Za-z0-9]', '', 'g'));
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into r from public.cgi_teacher_regs where user_id = auth.uid() and course = p_course and status <> 'cancelled' for update;
  if r.id is null then raise exception 'not_registered' using errcode = 'P0002'; end if;
  if v_code = '' then
    update public.cgi_teacher_regs set foc_code = null, foc_status = null, updated_at = now() where id = r.id;
    return jsonb_build_object('foc_code', null, 'foc_status', null);
  end if;
  if r.foc_code = v_code then return jsonb_build_object('foc_code', r.foc_code, 'foc_status', r.foc_status,
    'school', (select school from public.cgi_foc_codes where code = v_code)); end if;
  perform pg_advisory_xact_lock(hashtext('cgi_foc:' || v_code));
  select * into f from public.cgi_foc_codes where code = v_code and active;
  if f.code is null or f.course <> p_course then raise exception 'foc_invalid' using errcode = '22023'; end if;
  select count(*) into v_used from public.cgi_teacher_regs where foc_code = v_code and foc_status = 'granted' and status <> 'cancelled';
  update public.cgi_teacher_regs set foc_code = v_code,
         foc_status = case when v_used < f.seats then 'granted' else 'waitlist' end, updated_at = now()
   where id = r.id returning * into r;
  return jsonb_build_object('foc_code', r.foc_code, 'foc_status', r.foc_status, 'school', f.school);
end $$;

-- Quản trị: danh sách mã, số suất đã dùng / còn lại / đang chờ.
create or replace function public.cgi_foc_admin_list(p_course text default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('code', f.code, 'course', f.course, 'school', f.school, 'seats', f.seats,
            'contact', f.contact, 'active', f.active,
            'granted', (select count(*) from public.cgi_teacher_regs g where g.foc_code = f.code and g.foc_status = 'granted' and g.status <> 'cancelled'),
            'waitlist', (select count(*) from public.cgi_teacher_regs g where g.foc_code = f.code and g.foc_status = 'waitlist' and g.status <> 'cancelled'))
          order by f.school)
     from public.cgi_foc_codes f where p_course is null or f.course = p_course), '[]'::jsonb);
end $$;

-- Quản trị: duyệt / từ chối suất miễn phí của một người (vd. người trong danh sách chờ).
create or replace function public.cgi_foc_admin_set(p_reg uuid, p_status text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs;
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_status not in ('granted', 'waitlist', 'denied') then raise exception 'status_invalid' using errcode = '22023'; end if;
  update public.cgi_teacher_regs set foc_status = p_status, updated_at = now() where id = p_reg and foc_code is not null returning * into r;
  if r.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'cgi_teacher.foc_set', 'cgi_teacher_reg', r.id, jsonb_build_object('foc_code', r.foc_code, 'foc_status', r.foc_status));
  return jsonb_build_object('id', r.id, 'foc_code', r.foc_code, 'foc_status', r.foc_status);
end $$;

-- cgi_teacher_me: thêm mã suất và trạng thái
create or replace function public.cgi_teacher_me()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare id jsonb; regs jsonb;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  id := public.auth_my_identity();
  select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'course', g.course, 'full_name', g.full_name, 'gender', g.gender,
           'birth_year', g.birth_year, 'phone', g.phone, 'email', g.email, 'address', g.address, 'school', g.school,
           'department', g.department, 'homeroom', g.homeroom, 'id_number', g.id_number, 'photo_consent', g.photo_consent,
           'status', g.status, 'cert_url', g.cert_url, 'cert_issued_at', g.cert_issued_at, 'created_at', g.created_at,
           'photo_path', g.photo_path, 'foc_code', g.foc_code, 'foc_status', g.foc_status,
           'foc_school', (select f.school from public.cgi_foc_codes f where f.code = g.foc_code))
           order by g.created_at desc), '[]'::jsonb)
    into regs from public.cgi_teacher_regs g where g.user_id = auth.uid() and g.status <> 'cancelled';
  return jsonb_build_object(
    'full_name', id ->> 'full_name', 'student_code', id ->> 'student_code', 'email', id ->> 'email',
    'is_admin', public.is_admin(), 'regs', regs,
    'files', case when jsonb_array_length(regs) > 0
                  then coalesce((select value from public.app_settings where key = 'cgi_teacher.files'), '[]'::jsonb)
                  else '[]'::jsonb end);
end $$;

do $$
declare f text;
begin
  foreach f in array array['public.cgi_teacher_use_foc(text, text)', 'public.cgi_foc_admin_list(text)',
                           'public.cgi_foc_admin_set(uuid, text)', 'public.cgi_teacher_me()'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
