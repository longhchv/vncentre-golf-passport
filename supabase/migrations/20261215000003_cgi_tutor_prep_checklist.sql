-- Spec 39 · cgi.vncentre.net: checklist chuẩn bị khoá CGI trong tài khoản của 3 National CGI Tutor.
--   Mỗi khoá (cgi05, cgi06…) có một danh sách hạng mục; lần đầu mở khoá thì sao từ mẫu chung (app_settings 'cgi_tutor.prep_template').
--   3 Tutor dùng chung: đổi trạng thái, người phụ trách, ghi chú, thêm / sửa / xoá hạng mục; số lượng theo lớp 16 hoặc 32,
--   hạn chót = ngày khai giảng − số ngày chuẩn bị trước.
-- Quyền: chỉ tài khoản có mã VNC nằm trong app_settings 'cgi_tutor.codes'. Bảng không mở đọc / ghi trực tiếp, chỉ qua hàm.

-------------------------------------------------------------------------------
-- 0. Cài đặt
-------------------------------------------------------------------------------
insert into public.app_settings (key, value, description_vi, description_en, is_public) values
  ('cgi_tutor.codes', '["VNC-001492"]',
   'cgi.vncentre.net: mã VNC của các National CGI Tutor (được dùng checklist chuẩn bị khoá)',
   'cgi.vncentre.net: VNC codes of National CGI Tutors (course prep checklist access)', false),
  ('cgi_tutor.prep_template', '[
 {
  "id": "i01",
  "group": "Nhận diện",
  "title": "Backdrop CGI",
  "q16": 1,
  "q32": 1,
  "unit": "tấm",
  "days": 7,
  "spec": "In theo file thiết kế CGI; chốt kích thước theo chỗ đặt tại trường"
 },
 {
  "id": "i02",
  "group": "Nhận diện",
  "title": "Banner CGI",
  "q16": 2,
  "q32": 2,
  "unit": "cái",
  "days": 7,
  "spec": "Kèm chân đứng; 1 ở lối vào, 1 ở khu thực hành"
 },
 {
  "id": "i03",
  "group": "Nhận diện",
  "title": "Cờ phướn (nếu cần)",
  "q16": 4,
  "q32": 6,
  "unit": "cái",
  "days": 7,
  "spec": "Tuỳ chọn, khi học ở sân trường hoặc ngoài sân"
 },
 {
  "id": "i04",
  "group": "Trình chiếu",
  "title": "TV hoặc máy chiếu + màn chiếu",
  "q16": 1,
  "q32": 1,
  "unit": "bộ",
  "days": 3,
  "spec": "Thử trước tại phòng học; đủ to để 32 người cùng xem"
 },
 {
  "id": "i05",
  "group": "Trình chiếu",
  "title": "Laptop trình chiếu + 1 máy dự phòng",
  "q16": 2,
  "q32": 2,
  "unit": "cái",
  "days": 1,
  "spec": "Tải sẵn slide và video về máy, không phụ thuộc mạng"
 },
 {
  "id": "i06",
  "group": "Trình chiếu",
  "title": "Cáp HDMI + đầu chuyển USB-C/HDMI",
  "q16": 2,
  "q32": 2,
  "unit": "bộ",
  "days": 1,
  "spec": "Đủ dài từ bàn Tutor tới TV/máy chiếu"
 },
 {
  "id": "i07",
  "group": "Trình chiếu",
  "title": "Ổ cắm kéo dài",
  "q16": 2,
  "q32": 3,
  "unit": "cái",
  "days": 1,
  "spec": ""
 },
 {
  "id": "i08",
  "group": "Trình chiếu",
  "title": "Bút trình chiếu (clicker)",
  "q16": 1,
  "q32": 1,
  "unit": "cái",
  "days": 1,
  "spec": "Kèm pin dự phòng"
 },
 {
  "id": "i09",
  "group": "Trình chiếu",
  "title": "Loa + micro không dây",
  "q16": 1,
  "q32": 1,
  "unit": "bộ",
  "days": 1,
  "spec": "Cần cho phần thực hành ngoài sân"
 },
 {
  "id": "i10",
  "group": "Flipchart & văn phòng phẩm",
  "title": "Giá flipchart",
  "q16": 1,
  "q32": 2,
  "unit": "giá",
  "days": 3,
  "spec": "1 giá cho mỗi khu 16 học viên"
 },
 {
  "id": "i11",
  "group": "Flipchart & văn phòng phẩm",
  "title": "Giấy flipchart",
  "q16": 2,
  "q32": 4,
  "unit": "tập",
  "days": 3,
  "spec": ""
 },
 {
  "id": "i12",
  "group": "Flipchart & văn phòng phẩm",
  "title": "Bút dạ nhiều màu",
  "q16": 2,
  "q32": 4,
  "unit": "bộ",
  "days": 3,
  "spec": ""
 },
 {
  "id": "i13",
  "group": "Flipchart & văn phòng phẩm",
  "title": "Giấy nhớ (post-it)",
  "q16": 4,
  "q32": 8,
  "unit": "tập",
  "days": 3,
  "spec": ""
 },
 {
  "id": "i14",
  "group": "Flipchart & văn phòng phẩm",
  "title": "Băng dính giấy",
  "q16": 2,
  "q32": 3,
  "unit": "cuộn",
  "days": 3,
  "spec": "Dán giấy flipchart lên tường"
 },
 {
  "id": "i15",
  "group": "Tài liệu in",
  "title": "CGI Support Pack (tài liệu phát học viên)",
  "q16": 18,
  "q32": 34,
  "unit": "bộ",
  "days": 3,
  "spec": "1 bộ/học viên + 2 dự phòng; file in ở mục tài liệu Tutor trên cgi.vncentre.net"
 },
 {
  "id": "i16",
  "group": "Tài liệu in",
  "title": "Bìa khoá đào tạo và cấp chứng chỉ",
  "q16": 18,
  "q32": 34,
  "unit": "tờ",
  "days": 3,
  "spec": "1/học viên + 2 dự phòng"
 },
 {
  "id": "i17",
  "group": "Tài liệu in",
  "title": "Phiếu đánh giá khoá học (Course Assessment)",
  "q16": 18,
  "q32": 34,
  "unit": "tờ",
  "days": 3,
  "spec": "1/học viên + 2 dự phòng"
 },
 {
  "id": "i18",
  "group": "Tài liệu in",
  "title": "CGI Presentation and Tutor Notes",
  "q16": 3,
  "q32": 3,
  "unit": "bộ",
  "days": 3,
  "spec": "Cho 3 National Tutor"
 },
 {
  "id": "i19",
  "group": "Tài liệu in",
  "title": "Danh sách điểm danh 2 ngày + ký nhận",
  "q16": 2,
  "q32": 2,
  "unit": "bản",
  "days": 1,
  "spec": "Xuất từ danh sách đăng ký giáo viên"
 },
 {
  "id": "i20",
  "group": "Tài liệu in",
  "title": "CGI Digital Toolkit (nếu cần in)",
  "q16": null,
  "q32": null,
  "unit": "bộ",
  "days": 3,
  "spec": "Mặc định dùng bản điện tử trong tài khoản học viên"
 },
 {
  "id": "i21",
  "group": "Video trình chiếu",
  "title": "Video tổng hợp \"Hướng dẫn viên Golf Cộng đồng\"",
  "q16": 1,
  "q32": 1,
  "unit": "file",
  "days": 2,
  "spec": "Tải offline từ mục tài liệu Tutor"
 },
 {
  "id": "i22",
  "group": "Video trình chiếu",
  "title": "Video \"Huấn luyện viên Cộng đồng\"",
  "q16": 1,
  "q32": 1,
  "unit": "file",
  "days": 2,
  "spec": "Tải offline từ mục tài liệu Tutor"
 },
 {
  "id": "i23",
  "group": "Video trình chiếu",
  "title": "Video recap CGI 01 (VGA Media dựng)",
  "q16": 1,
  "q32": 1,
  "unit": "file",
  "days": 2,
  "spec": "Anh đang xác nhận chủ sở hữu trước khi dùng"
 },
 {
  "id": "i24",
  "group": "Video trình chiếu",
  "title": "Reel các khoá CGI trước",
  "q16": 1,
  "q32": 1,
  "unit": "bộ",
  "days": 2,
  "spec": "Tuỳ chọn, chiếu lúc đón học viên và giải lao"
 },
 {
  "id": "i25",
  "group": "Dụng cụ thực hành",
  "title": "Gậy tập (SNAG hoặc gậy nhẹ)",
  "q16": 16,
  "q32": 32,
  "unit": "gậy",
  "days": 5,
  "spec": "1 gậy/học viên; có vài gậy tay trái"
 },
 {
  "id": "i26",
  "group": "Dụng cụ thực hành",
  "title": "Bóng mềm / bóng tập",
  "q16": 60,
  "q32": 120,
  "unit": "quả",
  "days": 5,
  "spec": ""
 },
 {
  "id": "i27",
  "group": "Dụng cụ thực hành",
  "title": "Cọc đánh dấu (cone)",
  "q16": 40,
  "q32": 80,
  "unit": "cái",
  "days": 5,
  "spec": ""
 },
 {
  "id": "i28",
  "group": "Dụng cụ thực hành",
  "title": "Vòng mục tiêu (hula hoop)",
  "q16": 8,
  "q32": 16,
  "unit": "cái",
  "days": 5,
  "spec": ""
 },
 {
  "id": "i29",
  "group": "Dụng cụ thực hành",
  "title": "Cờ / cột mục tiêu",
  "q16": 4,
  "q32": 8,
  "unit": "cái",
  "days": 5,
  "spec": ""
 },
 {
  "id": "i30",
  "group": "Dụng cụ thực hành",
  "title": "Thảm hoặc hố putting di động",
  "q16": 4,
  "q32": 8,
  "unit": "bộ",
  "days": 5,
  "spec": ""
 },
 {
  "id": "i31",
  "group": "Dụng cụ thực hành",
  "title": "Xô / rổ đựng bóng",
  "q16": 4,
  "q32": 8,
  "unit": "cái",
  "days": 5,
  "spec": ""
 },
 {
  "id": "i32",
  "group": "Dụng cụ thực hành",
  "title": "Áo bib chia đội (4 màu)",
  "q16": 16,
  "q32": 32,
  "unit": "áo",
  "days": 5,
  "spec": "Chia nhóm 4 người"
 },
 {
  "id": "i33",
  "group": "Dụng cụ thực hành",
  "title": "Còi + đồng hồ bấm giờ",
  "q16": 2,
  "q32": 3,
  "unit": "bộ",
  "days": 5,
  "spec": ""
 },
 {
  "id": "i34",
  "group": "Dụng cụ thực hành",
  "title": "Thước dây",
  "q16": 1,
  "q32": 1,
  "unit": "cái",
  "days": 5,
  "spec": "Đo khoảng cách khi dựng trò chơi"
 },
 {
  "id": "i35",
  "group": "Dụng cụ thực hành",
  "title": "Hộp sơ cứu",
  "q16": 1,
  "q32": 1,
  "unit": "hộp",
  "days": 2,
  "spec": ""
 },
 {
  "id": "i36",
  "group": "Hậu cần",
  "title": "Nước uống chai 500 ml",
  "q16": 6,
  "q32": 10,
  "unit": "thùng 24 chai",
  "days": 2,
  "spec": "Ước 3 chai/người/ngày × 2 ngày, đã tính 3 Tutor và ban tổ chức"
 },
 {
  "id": "i37",
  "group": "Hậu cần",
  "title": "Thùng giữ lạnh / đá",
  "q16": 1,
  "q32": 2,
  "unit": "thùng",
  "days": 1,
  "spec": ""
 },
 {
  "id": "i38",
  "group": "Hậu cần",
  "title": "Chỗ để xe máy, ô tô",
  "q16": 1,
  "q32": 1,
  "unit": "khu",
  "days": 5,
  "spec": "Xác nhận số chỗ với nhà trường; gửi hướng dẫn gửi xe cho học viên trước 2 ngày"
 },
 {
  "id": "i39",
  "group": "Hậu cần",
  "title": "Thẻ học viên + dây đeo",
  "q16": 21,
  "q32": 37,
  "unit": "bộ",
  "days": 3,
  "spec": "Học viên + 5 dự phòng; in họ tên, đơn vị, mã VNC, mã QR"
 },
 {
  "id": "i40",
  "group": "Hậu cần",
  "title": "Thẻ Tutor / ban tổ chức",
  "q16": 6,
  "q32": 6,
  "unit": "cái",
  "days": 3,
  "spec": ""
 },
 {
  "id": "i41",
  "group": "Hậu cần",
  "title": "Bàn đăng ký + bút ký",
  "q16": 1,
  "q32": 1,
  "unit": "bàn",
  "days": 0,
  "spec": "Đặt ở lối vào, cạnh banner"
 },
 {
  "id": "i42",
  "group": "Hậu cần",
  "title": "Phương án khi mưa (phòng trong nhà)",
  "q16": 1,
  "q32": 1,
  "unit": "phòng",
  "days": 5,
  "spec": "Xác nhận với nhà trường"
 },
 {
  "id": "i43",
  "group": "Hậu cần",
  "title": "Người chụp ảnh / quay video",
  "q16": 1,
  "q32": 1,
  "unit": "người",
  "days": 5,
  "spec": ""
 },
 {
  "id": "i44",
  "group": "Hậu cần",
  "title": "Gửi checklist chuẩn bị cho học viên",
  "q16": 1,
  "q32": 1,
  "unit": "lần",
  "days": 3,
  "spec": "Nội dung ở mục Học viên chuẩn bị, bên dưới checklist"
 }
]',
   'cgi.vncentre.net: mẫu checklist chuẩn bị khoá CGI (sao cho mỗi khoá mới)',
   'cgi.vncentre.net: CGI course prep checklist template (copied for each new course)', false)
on conflict (key) do nothing;

-------------------------------------------------------------------------------
-- 1. Bảng
-------------------------------------------------------------------------------
create table if not exists public.cgi_prep_courses (
  course      text primary key check (course ~ '^[a-z0-9-]{2,30}$'),
  label       text not null default '',
  start_date  date,
  students    int  not null default 32 check (students between 1 and 200),
  updated_at  timestamptz not null default now(),
  updated_by  text
);

create table if not exists public.cgi_prep_items (
  id          uuid primary key default gen_random_uuid(),
  course      text not null references public.cgi_prep_courses (course) on delete cascade,
  sort        int  not null default 0,
  grp         text not null default '',
  title       text not null check (length(title) between 1 and 300),
  q16         numeric,
  q32         numeric,
  unit        text not null default '',
  days_before int,
  spec        text not null default '',
  status      text not null default 'todo' check (status in ('todo', 'doing', 'done', 'skip')),
  owner       text not null default '',
  note        text not null default '',
  updated_at  timestamptz not null default now(),
  updated_by  text
);
create index if not exists cgi_prep_items_course on public.cgi_prep_items (course, sort);

alter table public.cgi_prep_courses enable row level security;
alter table public.cgi_prep_items enable row level security;
revoke all on public.cgi_prep_courses from anon, authenticated;
revoke all on public.cgi_prep_items from anon, authenticated;

-------------------------------------------------------------------------------
-- 2. Hàm
-------------------------------------------------------------------------------
create or replace function public.cgi_is_tutor()
returns boolean language plpgsql stable security definer set search_path = public as $$
declare code text;
begin
  if auth.uid() is null then return false; end if;
  code := upper(coalesce(public.auth_my_identity() ->> 'student_code', ''));
  return code <> '' and exists (
    select 1 from public.app_settings s, jsonb_array_elements_text(s.value) c
     where s.key = 'cgi_tutor.codes' and upper(c) = code);
end $$;

create or replace function public.cgi_tutor_name()
returns text language sql stable security definer set search_path = public as $$
  select coalesce(nullif(public.auth_my_identity() ->> 'full_name', ''), public.auth_my_identity() ->> 'student_code');
$$;

-- Mở checklist một khoá (tạo khoá + sao mẫu nếu chưa có). Trả về danh sách khoá, thông tin khoá và các hạng mục.
create or replace function public.cgi_tutor_prep(p_course text default 'cgi05', p_label text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare c text := lower(trim(coalesce(p_course, '')));
begin
  if not public.cgi_is_tutor() then raise exception 'forbidden' using errcode = '42501'; end if;
  if c !~ '^[a-z0-9-]{2,30}$' then raise exception 'bad_course' using errcode = '22023'; end if;
  if not exists (select 1 from public.cgi_prep_courses where course = c) then
    insert into public.cgi_prep_courses (course, label, updated_by)
      values (c, coalesce(nullif(trim(p_label), ''), upper(c)), public.cgi_tutor_name());
    insert into public.cgi_prep_items (course, sort, grp, title, q16, q32, unit, days_before, spec, updated_by)
      select c, (t.ord * 10)::int, coalesce(t.x ->> 'group', ''), t.x ->> 'title',
             nullif(t.x ->> 'q16', '')::numeric, nullif(t.x ->> 'q32', '')::numeric,
             coalesce(t.x ->> 'unit', ''), nullif(t.x ->> 'days', '')::int, coalesce(t.x ->> 'spec', ''), 'mẫu'
        from public.app_settings s, jsonb_array_elements(s.value) with ordinality t(x, ord)
       where s.key = 'cgi_tutor.prep_template';
  end if;
  return jsonb_build_object(
    'courses', (select coalesce(jsonb_agg(jsonb_build_object('course', course, 'label', label) order by course desc), '[]'::jsonb)
                  from public.cgi_prep_courses),
    'course', (select to_jsonb(k) from public.cgi_prep_courses k where k.course = c),
    'items', (select coalesce(jsonb_agg(to_jsonb(i) - 'course' order by i.sort, i.title), '[]'::jsonb)
                from public.cgi_prep_items i where i.course = c));
end $$;

create or replace function public.cgi_tutor_prep_course_set(p_course text, p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.cgi_is_tutor() then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.cgi_prep_courses set
    label      = case when p ? 'label' then left(coalesce(p ->> 'label', ''), 200) else label end,
    start_date = case when p ? 'start_date' then nullif(p ->> 'start_date', '')::date else start_date end,
    students   = case when p ? 'students' then (p ->> 'students')::int else students end,
    updated_at = now(), updated_by = public.cgi_tutor_name()
   where course = p_course;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  return (select to_jsonb(k) from public.cgi_prep_courses k where k.course = p_course);
end $$;

-- Sửa một hạng mục: chỉ các khoá có trong p được đổi.
create or replace function public.cgi_tutor_prep_item_set(p_id uuid, p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_prep_items;
begin
  if not public.cgi_is_tutor() then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.cgi_prep_items set
    status      = case when p ? 'status' then p ->> 'status' else status end,
    owner       = case when p ? 'owner' then left(coalesce(p ->> 'owner', ''), 120) else owner end,
    note        = case when p ? 'note' then left(coalesce(p ->> 'note', ''), 2000) else note end,
    grp         = case when p ? 'grp' then left(coalesce(p ->> 'grp', ''), 120) else grp end,
    title       = case when p ? 'title' then left(p ->> 'title', 300) else title end,
    q16         = case when p ? 'q16' then nullif(p ->> 'q16', '')::numeric else q16 end,
    q32         = case when p ? 'q32' then nullif(p ->> 'q32', '')::numeric else q32 end,
    unit        = case when p ? 'unit' then left(coalesce(p ->> 'unit', ''), 60) else unit end,
    days_before = case when p ? 'days_before' then nullif(p ->> 'days_before', '')::int else days_before end,
    spec        = case when p ? 'spec' then left(coalesce(p ->> 'spec', ''), 1000) else spec end,
    updated_at = now(), updated_by = public.cgi_tutor_name()
   where id = p_id
  returning * into r;
  if r.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  return to_jsonb(r) - 'course';
end $$;

create or replace function public.cgi_tutor_prep_item_add(p_course text, p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_prep_items;
begin
  if not public.cgi_is_tutor() then raise exception 'forbidden' using errcode = '42501'; end if;
  insert into public.cgi_prep_items (course, sort, grp, title, q16, q32, unit, days_before, spec, owner, note, updated_by)
  values (p_course,
          coalesce((select max(sort) from public.cgi_prep_items where course = p_course), 0) + 10,
          left(coalesce(p ->> 'grp', 'Khác'), 120), left(coalesce(nullif(trim(p ->> 'title'), ''), 'Hạng mục mới'), 300),
          nullif(p ->> 'q16', '')::numeric, nullif(p ->> 'q32', '')::numeric, left(coalesce(p ->> 'unit', ''), 60),
          nullif(p ->> 'days_before', '')::int, left(coalesce(p ->> 'spec', ''), 1000),
          left(coalesce(p ->> 'owner', ''), 120), left(coalesce(p ->> 'note', ''), 2000), public.cgi_tutor_name())
  returning * into r;
  return to_jsonb(r) - 'course';
end $$;

create or replace function public.cgi_tutor_prep_item_delete(p_id uuid)
returns boolean language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.cgi_is_tutor() then raise exception 'forbidden' using errcode = '42501'; end if;
  delete from public.cgi_prep_items where id = p_id;
  return found;
end $$;

-------------------------------------------------------------------------------
-- 3. Khoá CGI 05 làm sẵn
-------------------------------------------------------------------------------
insert into public.cgi_prep_courses (course, label, start_date, students, updated_by)
values ('cgi05', 'CGI 05 · 19–20/12/2026 · TH Kim Liên A, Hà Nội', '2026-12-19', 32, 'mẫu')
on conflict (course) do nothing;
insert into public.cgi_prep_items (course, sort, grp, title, q16, q32, unit, days_before, spec, updated_by)
select 'cgi05', (t.ord * 10)::int, coalesce(t.x ->> 'group', ''), t.x ->> 'title',
       nullif(t.x ->> 'q16', '')::numeric, nullif(t.x ->> 'q32', '')::numeric,
       coalesce(t.x ->> 'unit', ''), nullif(t.x ->> 'days', '')::int, coalesce(t.x ->> 'spec', ''), 'mẫu'
  from public.app_settings s, jsonb_array_elements(s.value) with ordinality t(x, ord)
 where s.key = 'cgi_tutor.prep_template'
   and not exists (select 1 from public.cgi_prep_items where course = 'cgi05');

-------------------------------------------------------------------------------
-- 4. Quyền gọi hàm
-------------------------------------------------------------------------------
do $$
declare f text;
begin
  foreach f in array array['public.cgi_is_tutor()', 'public.cgi_tutor_name()', 'public.cgi_tutor_prep(text, text)',
                           'public.cgi_tutor_prep_course_set(text, jsonb)', 'public.cgi_tutor_prep_item_set(uuid, jsonb)',
                           'public.cgi_tutor_prep_item_add(text, jsonb)', 'public.cgi_tutor_prep_item_delete(uuid)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
