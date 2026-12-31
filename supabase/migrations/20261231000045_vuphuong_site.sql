-- Spec 41 · vuphuong.vncentre.net — "My Golf Course Collection", bộ sưu tập sân golf của ông Vũ Phương.
--   - Mỗi sân (theo số thứ tự) là một cột mốc; khoảnh khắc, sự kiện, di sản, chuyến đi gắn quanh số sân.
--   - vuphuong_items: kind = course | moment. Trang công khai đọc vuphuong_public() (anon).
--   - Sửa qua hàm vuphuong_* (admin Golf Passport hoặc người trong vuphuong_editors). Xoá = ẩn (deleted_at), khôi phục được.
--   - Kho ảnh công khai 'vuphuong'. Đăng nhập dùng chung Golf Passport: /sso?app=vuphuong (login-link cũng phải triển khai lại).
-- Chỉ thêm, chạy lại nhiều lần không lỗi, không xoá dữ liệu.

create table if not exists public.vuphuong_items (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('course', 'moment')),
  num integer not null check (num between 1 and 9999),
  data jsonb not null check (jsonb_typeof(data) = 'object' and pg_column_size(data) <= 60000),
  published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id) on delete set null,
  deleted_at timestamptz
);
create unique index if not exists vuphuong_course_num on public.vuphuong_items (num) where kind = 'course' and deleted_at is null;
create index if not exists vuphuong_items_num on public.vuphuong_items (kind, num);
alter table public.vuphuong_items enable row level security;   -- không policy: chỉ đọc/ghi qua hàm

create table if not exists public.vuphuong_editors (
  user_id uuid primary key references auth.users(id) on delete cascade,
  granted_by uuid references auth.users(id) on delete set null,
  granted_at timestamptz not null default now()
);
alter table public.vuphuong_editors enable row level security;

create or replace function public.vuphuong_can_edit()
returns boolean language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (public.is_admin() or exists (select 1 from public.vuphuong_editors e where e.user_id = auth.uid()))
$$;

create or replace function public.vuphuong_public()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'courses', coalesce((select jsonb_agg(jsonb_build_object('num', num, 'data', data) order by num desc)
      from public.vuphuong_items where kind = 'course' and published and deleted_at is null), '[]'),
    'moments', coalesce((select jsonb_agg(jsonb_build_object('num', m.num, 'data', m.data) order by m.num desc, m.data ->> 'date', m.created_at)
      from public.vuphuong_items m where m.kind = 'moment' and m.published and m.deleted_at is null
        and exists (select 1 from public.vuphuong_items c where c.kind = 'course' and c.num = m.num and c.published and c.deleted_at is null)), '[]'))
$$;

create or replace function public.vuphuong_me()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('can_edit', public.vuphuong_can_edit(), 'is_admin', auth.uid() is not null and public.is_admin(),
    'name', (select p.full_name from public.profiles p where p.user_id = auth.uid()))
$$;

create or replace function public.vuphuong_all()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.vuphuong_can_edit() then raise exception 'forbidden' using errcode = '42501'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'kind', kind, 'num', num, 'data', data, 'published', published)
    order by num desc, data ->> 'date', created_at), '[]') from public.vuphuong_items where deleted_at is null);
end $$;

create or replace function public.vuphuong_save(p_id uuid, p_kind text, p_num integer, p_data jsonb, p_published boolean default true)
returns uuid language plpgsql volatile security definer set search_path = public as $$
declare v_id uuid; v_old integer; ph jsonb;
begin
  if not public.vuphuong_can_edit() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_kind = 'course' and btrim(coalesce(p_data ->> 'name', '')) = '' then raise exception 'name_required' using errcode = '22023'; end if;
  if p_kind = 'moment' and btrim(coalesce(p_data ->> 'title', '')) = '' then raise exception 'title_required' using errcode = '22023'; end if;
  if jsonb_typeof(coalesce(p_data -> 'photos', '[]')) <> 'array' then raise exception 'bad_photos' using errcode = '22023'; end if;
  for ph in select * from jsonb_array_elements(coalesce(p_data -> 'photos', '[]')) loop
    if coalesce(ph ->> 'path', '') !~ '^[0-9a-z/_-]{1,120}\.(jpg|webp|png)$' then raise exception 'bad_photos' using errcode = '22023'; end if;
  end loop;
  if p_kind = 'moment' and not exists (select 1 from public.vuphuong_items where kind = 'course' and num = p_num and deleted_at is null) then
    raise exception 'course_not_found' using errcode = 'P0002'; end if;
  if p_kind = 'course' and exists (select 1 from public.vuphuong_items where kind = 'course' and num = p_num and deleted_at is null and id is distinct from p_id) then
    raise exception 'num_taken' using errcode = '23505'; end if;
  if p_id is null then
    insert into public.vuphuong_items (kind, num, data, published, updated_by) values (p_kind, p_num, p_data, coalesce(p_published, true), auth.uid())
    returning id into v_id;
  else
    select num into v_old from public.vuphuong_items where id = p_id and kind = p_kind and deleted_at is null for update;
    if v_old is null then raise exception 'not_found' using errcode = 'P0002'; end if;
    update public.vuphuong_items set num = p_num, data = p_data, published = coalesce(p_published, true), updated_at = now(), updated_by = auth.uid()
     where id = p_id returning id into v_id;
    -- đổi số sân: những gì gắn quanh sân đi theo
    if p_kind = 'course' and v_old <> p_num then
      update public.vuphuong_items set num = p_num, updated_at = now() where kind = 'moment' and num = v_old and deleted_at is null;
    end if;
  end if;
  return v_id;
end $$;

create or replace function public.vuphuong_delete(p_id uuid, p_restore boolean default false)
returns void language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.vuphuong_can_edit() then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.vuphuong_items set deleted_at = case when p_restore then null else now() end, updated_at = now(), updated_by = auth.uid() where id = p_id;
end $$;

create or replace function public.vuphuong_editors_list()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('user_id', e.user_id, 'name', p.full_name) order by e.granted_at), '[]')
    from public.vuphuong_editors e left join public.profiles p on p.user_id = e.user_id);
end $$;

-- p_contact: mã VNC (VNC-001492), email hoặc số điện thoại của tài khoản Golf Passport đã có
create or replace function public.vuphuong_editor_grant(p_contact text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_user uuid; c text := btrim(coalesce(p_contact, '')); d text := regexp_replace(coalesce(p_contact, ''), '\D', '', 'g');
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if c = '' then return jsonb_build_object('error', 'not_found'); end if;
  if position('@' in c) > 0 then
    select id into v_user from auth.users where lower(email) = lower(c) limit 1;
  elsif c ~* '^\s*vnc' or length(d) = 6 then
    select g.user_id into v_user from public.students s
      join public.student_guardians sg on sg.student_id = s.id and sg.relationship = 'self' and sg.deleted_at is null
      join public.guardians g on g.id = sg.guardian_id and g.deleted_at is null and g.user_id is not null
     where s.student_code = 'VNC-' || d and s.deleted_at is null limit 1;
  elsif length(d) >= 9 then
    if d like '0%' then d := '84' || substr(d, 2); end if;
    select id into v_user from auth.users where phone = d or phone = '+' || d limit 1;
  end if;
  if v_user is null then return jsonb_build_object('error', 'not_found'); end if;
  insert into public.vuphuong_editors (user_id, granted_by) values (v_user, auth.uid()) on conflict (user_id) do nothing;
  return jsonb_build_object('ok', true, 'name', (select full_name from public.profiles where user_id = v_user));
end $$;

create or replace function public.vuphuong_editor_revoke(p_user uuid)
returns void language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  delete from public.vuphuong_editors where user_id = p_user;
end $$;

do $$
declare f text;
begin
  foreach f in array array['public.vuphuong_can_edit()', 'public.vuphuong_public()', 'public.vuphuong_me()', 'public.vuphuong_all()',
      'public.vuphuong_save(uuid, text, integer, jsonb, boolean)', 'public.vuphuong_delete(uuid, boolean)', 'public.vuphuong_editors_list()',
      'public.vuphuong_editor_grant(text)', 'public.vuphuong_editor_revoke(uuid)'] loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  grant execute on function public.vuphuong_public() to anon;
end $$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('vuphuong', 'vuphuong', true, 10485760, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;
drop policy if exists "vuphuong: biên tập tải" on storage.objects;
create policy "vuphuong: biên tập tải" on storage.objects for insert to authenticated
  with check (bucket_id = 'vuphuong' and public.vuphuong_can_edit());
drop policy if exists "vuphuong: biên tập xoá" on storage.objects;
create policy "vuphuong: biên tập xoá" on storage.objects for delete to authenticated
  using (bucket_id = 'vuphuong' and public.vuphuong_can_edit());

update public.app_settings
   set value = value || '{"vuphuong": ["vuphuong.vncentre.net"]}'::jsonb
 where key = 'sso.apps' and not (value ? 'vuphuong');

-- Nội dung ban đầu: 49 sân (500–552) và 26 khoảnh khắc, rút gọn từ Facebook của ông Vũ Phương. Chỉ nạp khi bảng còn trống.
do $$
begin
  if exists (select 1 from public.vuphuong_items) then return; end if;
  insert into public.vuphuong_items (kind, num, data) values
    ('course', 552, '{"name":"Nui Coc National Golf Club","country":"Việt Nam","place":"Hồ Núi Cốc, Thái Nguyên","date":"2026-12-23","lat":21.58,"lng":105.7,"trip":"Các sân mới ở Việt Nam","specs":"18 hố, par 71, 7.055 yard","designer":"Tom Pearson","story":"Một số hố áp sát mép nước hồ Núi Cốc. Từ trên cao, tầm nhìn bao quát mặt hồ và dãy Tam Đảo phía xa.","scene":"l"}'::jsonb),
    ('course', 551, '{"name":"Gunung Geulis Country Club","country":"Indonesia","place":"Bogor, Tây Java","date":"2026-11-19","lat":-6.65,"lng":106.87,"trip":"Indonesia, tháng 11/2026","specs":"36 hố","designer":"Thomson, Wolveridge & Perrett","story":"Vòng golf trên sân West, ngay sau khóa học và kỳ thi nâng cao trình độ đánh giá độ khó sân theo WHS, thực hành cũng tại đây.","scene":"v"}'::jsonb),
    ('course', 550, '{"name":"Rancamaya Golf and Country Club","country":"Indonesia","place":"Bogor, Tây Java","date":"2026-11-18","lat":-6.67,"lng":106.84,"trip":"Indonesia, tháng 11/2026","specs":"18 hố, par 72, 6.853 yard, CR 73.4, Slope 140","designer":"Ted Robinson Sr.","opened":"1995","story":"Nhiều đường golf nhìn thẳng ra núi Salak. Đây là mốc sân thứ 550.","scene":"v"}'::jsonb),
    ('course', 549, '{"name":"Hyatt Regency Yogyakarta","country":"Indonesia","place":"Yogyakarta","date":"2026-11-15","lat":-7.73,"lng":110.37,"trip":"Indonesia, tháng 11/2026","designer":"Fisette Golf Design","opened":"1997","story":"Kiến trúc lấy cảm hứng từ đền cổ Borobudur. Từ hầu hết mọi góc sân đều nhìn thấy núi lửa Merapi.","scene":"v"}'::jsonb),
    ('course', 548, '{"name":"Padang Golf Adisutjipto","country":"Indonesia","place":"Sleman, Yogyakarta","date":"2026-11-13","lat":-7.78,"lng":110.43,"trip":"Indonesia, tháng 11/2026","specs":"18 hố, par 72, 5.945 m, CR 72.3, Slope 135","story":"Sân nằm trong căn cứ không quân, ban đầu phục vụ lực lượng Không quân Indonesia, đầu những năm 1990 mở rộng lên 18 hố.","scene":"v"}'::jsonb),
    ('course', 547, '{"name":"Merapi Golf Club","country":"Indonesia","place":"Cangkringan, Yogyakarta","date":"2026-11-11","lat":-7.62,"lng":110.45,"trip":"Indonesia, tháng 11/2026","specs":"18 hố, par 72, 6.488 m, CR 74.6, Slope 143","designer":"Thomson, Wolveridge & Perrett","story":"Nằm trên sườn nam núi Merapi, một trong những núi lửa hoạt động nổi tiếng nhất thế giới.","scene":"v"}'::jsonb),
    ('course', 546, '{"name":"Glory Golf Club & City","country":"Việt Nam","place":"Phổ Yên, Thái Nguyên","date":"2026-11-04","lat":21.4,"lng":105.75,"trip":"Các sân mới ở Việt Nam","specs":"Mở tạm 18 trong 27 hố","story":"Cao độ khác nhau, fairway mấp mô, phải tính kỹ từng cú đánh. Một sân để kiểm tra trình độ của chính mình.","scene":"m"}'::jsonb),
    ('course', 545, '{"name":"Waikele Country Club","country":"Mỹ","place":"Waipahu, Hawaii","date":"2026-10-02","lat":21.4,"lng":-158.01,"trip":"Hawaii, tháng 9 đến 10/2026","specs":"18 hố, par 72, 6.663 yard","designer":"Ted Robinson","opened":"1993","story":"Nhìn ra Trân Châu Cảng, Diamond Head và dãy Waianae. Sân cuối cùng của chuyến đi trước khi trở về nhà.","scene":"s"}'::jsonb),
    ('course', 544, '{"name":"Olomana Golf Links","country":"Mỹ","place":"Waimanalo, Hawaii","date":"2026-09-29","lat":21.36,"lng":-157.75,"trip":"Hawaii, tháng 9 đến 10/2026","specs":"18 hố, par 72, 6.306 yard, CR 70.6, Slope 127","designer":"Bob Baldock","opened":"1968","story":"Sân yêu thích của Tổng thống Barack Obama, nơi ông tập golf từ thời niên thiếu.","scene":"m"}'::jsonb),
    ('course', 543, '{"name":"Ala Wai Golf Course","country":"Mỹ","place":"Honolulu, Hawaii","date":"2026-09-27","lat":21.28,"lng":-157.82,"trip":"Hawaii, tháng 9 đến 10/2026","specs":"18 hố, par 70, 6.208 yard, CR 69.8, Slope 118","designer":"Donald MacKay","opened":"1931","story":"Sân công cộng ngay sát Waikiki, nổi tiếng là một trong những sân golf bận rộn nhất thế giới.","scene":"s"}'::jsonb),
    ('course', 542, '{"name":"Hawaii Prince Golf Club","country":"Mỹ","place":"Ewa Beach, Hawaii","date":"2026-09-26","lat":21.33,"lng":-158.02,"trip":"Hawaii, tháng 9 đến 10/2026","specs":"27 hố","designer":"Arnold Palmer và Ed Seay","opened":"1992","story":"Ba vòng 9 hố ghép thành ba lựa chọn 18 hố, có 10 hồ nước và 90 bẫy cát.","scene":"s"}'::jsonb),
    ('course', 541, '{"name":"Ted Makalena Golf Course","country":"Mỹ","place":"Waipahu, Hawaii","date":"2026-09-24","lat":21.38,"lng":-158,"trip":"Hawaii, tháng 9 đến 10/2026","specs":"18 hố, par 71, 5.976 yard","designer":"Bob Baldock và Robert L.","story":"Mang tên Ted Makalena, golfer đầu tiên sinh ra tại Hawaii vô địch một giải PGA Tour (Hawaiian Open 1966).","scene":"s"}'::jsonb),
    ('course', 540, '{"name":"Montana Golf Club","country":"Việt Nam","place":"Phú Thọ","date":"2026-06-08","lat":20.9,"lng":105.5,"trip":"Các sân mới ở Việt Nam","designer":"Olazabal Design","story":"Phong cách Tây Ban Nha với triết lý “Flamenco Swing”: fairway uốn lượn như dải lụa bên núi đá vôi.","scene":"m"}'::jsonb),
    ('course', 539, '{"name":"Eagle Vines Golf Club","country":"Mỹ","place":"Napa Valley, California","date":"2026-05-24","lat":38.19,"lng":-122.25,"trip":"Châu Mỹ, tháng 5/2026","specs":"18 hố, par 72, 7.297 yard, CR 75.1, Slope 140","designer":"Johnny Miller","story":"Sân nằm giữa những vườn nho Napa Valley, chơi trước khi tạm biệt nước Mỹ.","scene":"y"}'::jsonb),
    ('course', 538, '{"name":"Spring Valley Golf Course","country":"Mỹ","place":"Milpitas, California","date":"2026-05-22","lat":37.45,"lng":-121.86,"trip":"Châu Mỹ, tháng 5/2026","specs":"18 hố, par 70, 6.139 yard","designer":"Ray Anderson","opened":"1956","story":"Sân công cộng lâu đời trên địa hình đồi nhẹ, có những hố par 3 đẹp hướng ra hồ Calaveras.","scene":"l"}'::jsonb),
    ('course', 537, '{"name":"Tucán Golf Club","country":"Panama","place":"Gần thành phố Panama","date":"2026-05-18","lat":8.98,"lng":-79.6,"trip":"Châu Mỹ, tháng 5/2026","specs":"18 hố, par 72, 6.618 yard, CR 74.4, Slope 136","designer":"Jeffrey Myers (thiết kế lại)","story":"Chín hố giáp rừng nhiệt đới, chín hố nhìn ra Kênh đào Panama, có thể ngắm tàu thuyền đi qua ngay trong lúc chơi.","country_no":75,"scene":"l"}'::jsonb),
    ('course', 536, '{"name":"Club de Golf La Cima","country":"Colombia","place":"La Calera, gần Bogotá","date":"2026-05-14","lat":4.75,"lng":-73.95,"trip":"Châu Mỹ, tháng 5/2026","specs":"18 hố, par 70, 6.074 yard","designer":"Boris Sokoloff","opened":"1990","story":"Ngày 13/05/2026, một kỷ lục cá nhân: đi bộ trọn 18 hố ở độ cao khoảng 3.000 m. Người chơi ở đây gọi là “golf trên mây”. Không khí loãng khiến bóng bay xa hơn, còn nhịp tim thì đập nhanh hơn.","country_no":74,"scene":"m"}'::jsonb),
    ('course', 535, '{"name":"Valle del Sol","country":"Costa Rica","place":"Santa Ana, San José","date":"2026-05-12","lat":9.94,"lng":-84.19,"trip":"Châu Mỹ, tháng 5/2026","specs":"18 hố, 7.011 yard, CR 73.2, Slope 145","designer":"Tracy D. May","opened":"1997","story":"Nơi thường xuyên tổ chức giải vô địch nghiệp dư Costa Rica.","scene":"m"}'::jsonb),
    ('course', 533, '{"name":"Miccosukee Golf & Country Club","country":"Mỹ","place":"Miami, Florida","date":"2026-05-06","lat":25.71,"lng":-80.42,"trip":"Châu Mỹ, tháng 5/2026","specs":"27 hố, hơn 7.200 yard","designer":"Mark Mahannah","story":"Ba sân 9 hố Marlin, Dolphin và Barracuda. Barracuda khó nhất, có hố par 3 nằm trên đảo.","scene":"l"}'::jsonb),
    ('course', 532, '{"name":"Palmetto Golf Course","country":"Mỹ","place":"Miami, Florida","date":"2026-05-05","lat":25.63,"lng":-80.34,"trip":"Châu Mỹ, tháng 5/2026","specs":"18 hố, par 70, 6.648 yard","designer":"Dick Wilson","opened":"1959","story":"Kênh nước uốn lượn chạy dọc và cắt ngang những fairway rợp bóng cây.","scene":"l"}'::jsonb),
    ('course', 531, '{"name":"Orangebrook Golf & Country Club","country":"Mỹ","place":"Hollywood, Florida","date":"2026-05-01","lat":26,"lng":-80.17,"trip":"Châu Mỹ, tháng 5/2026","specs":"36 hố","opened":"1933","story":"Jack Nicklaus và Deane Beman từng thắng giải đôi nam nghiệp dư tại đây năm 1960.","scene":"l"}'::jsonb),
    ('course', 530, '{"name":"Spring City Golf & Lake Resort","country":"Trung Quốc","place":"Côn Minh, Vân Nam","date":"2026-04-13","lat":24.9,"lng":103.1,"trip":"Côn Minh, tháng 4/2026","specs":"Hai sân 18 hố","designer":"Jack Nicklaus và Robert Trent Jones Jr.","story":"Chơi trong chương trình “Swing to Kunming 2026”. Đây là mốc sân thứ 530.","scene":"l"}'::jsonb),
    ('course', 529, '{"name":"Bombay Presidency Golf Club","country":"Ấn Độ","place":"Mumbai","date":"2025-11-28","lat":19.04,"lng":72.9,"trip":"Ấn Độ Dương và Mumbai, tháng 11/2025","specs":"18 hố, par 70, 6.238 yard, CR 70.9, Slope 127","designer":"Nelson & Haworth (thiết kế lại 2009)","opened":"1927","story":"Bunker sâu, hồ nước và gió biển thay đổi liên tục.","scene":"l"}'::jsonb),
    ('course', 528, '{"name":"Seychelles Golf Club","country":"Seychelles","place":"Anse aux Pins","date":"2025-11-24","lat":-4.7,"lng":55.52,"trip":"Ấn Độ Dương và Mumbai, tháng 11/2025","story":"Một sân mộc mạc ngay sát biển, bao quanh là hàng dừa.","country_no":72,"scene":"s"}'::jsonb),
    ('course', 527, '{"name":"International Golf Club du Rova","country":"Madagascar","place":"Antananarivo","date":"2025-11-23","lat":-18.82,"lng":47.45,"trip":"Ấn Độ Dương và Mumbai, tháng 11/2025","specs":"18 hố, par 71, 5.591 m","opened":"1959","story":"Viên ngọc xanh của Madagascar, sân 18 hố duy nhất trên Đảo Lớn.","country_no":71,"scene":"h"}'::jsonb),
    ('course', 526, '{"name":"Mauritius Gymkhana Club","country":"Mauritius","place":"Vacoas","date":"2025-11-20","lat":-20.3,"lng":57.49,"trip":"Ấn Độ Dương và Mumbai, tháng 11/2025","specs":"18 hố, par 68, 5.600 m","opened":"1844","story":"Sân golf cổ nhất Mauritius và là một trong những sân cổ nhất ngoài quần đảo Anh.","scene":"h"}'::jsonb),
    ('course', 525, '{"name":"Tamarina Golf Club","country":"Mauritius","place":"Tamarin","date":"2025-11-19","lat":-20.34,"lng":57.38,"trip":"Ấn Độ Dương và Mumbai, tháng 11/2025","specs":"18 hố, par 72, 6.752 m","designer":"Rodney Wright","story":"Ngọn Rempart hiện ra phía sau hầu hết các hố golf.","country_no":70,"scene":"m"}'::jsonb),
    ('course', 524, '{"name":"Impian Golf & Country Club","country":"Malaysia","place":"Kajang, Selangor","date":"2025-11-02","lat":2.95,"lng":101.8,"trip":"Kuala Lumpur, tháng 10 đến 11/2025","specs":"18 hố, par 72, 6.245 m, CR 73.1, Slope 132","designer":"Ross Watson","opened":"1994","story":"Fairway hẹp và mấp mô, green nhanh, khá thách thức với golfer.","scene":"h"}'::jsonb),
    ('course', 523, '{"name":"Staffield Country Resort","country":"Malaysia","place":"Negeri Sembilan","date":"2025-10-29","lat":2.83,"lng":101.85,"trip":"Kuala Lumpur, tháng 10 đến 11/2025","specs":"27 hố","designer":"Graham Marsh và Ross Watson","opened":"1994","story":"Sau khi mở cửa đã nhanh chóng được bình chọn là một trong những sân tốt nhất Malaysia.","scene":"h"}'::jsonb),
    ('course', 522, '{"name":"Blue Diamond Golf Links","country":"Việt Nam","place":"Quảng Trị","date":"2025-09-25","lat":17,"lng":107.2,"trip":"Các sân mới ở Việt Nam","specs":"18 hố, 7.245 yard","designer":"Greg Norman","story":"Một sân golf mới của Việt Nam, do “Cá mập trắng” Greg Norman thiết kế.","scene":"s"}'::jsonb),
    ('course', 521, '{"name":"Borneo Golf & Country Club","country":"Malaysia","place":"Papar, Sabah","date":"2025-09-09","lat":5.58,"lng":115.85,"trip":"Sabah, tháng 9/2025","specs":"18 hố, par 72, 6.546 m, CR 75.0, Slope 137","designer":"Jack Nicklaus","opened":"1997","story":"Sân kiểu links, vòng golf cuối cùng trước khi tạm biệt Sabah.","scene":"s"}'::jsonb),
    ('course', 520, '{"name":"Dalit Bay Golf & Country Club","country":"Malaysia","place":"Gần Kota Kinabalu, Sabah","date":"2025-09-07","lat":6.17,"lng":116.15,"trip":"Sabah, tháng 9/2025","specs":"18 hố, par 72, 6.369 m, CR 73.2, Slope 133","designer":"Ted Parslow","opened":"1996","story":"Sân cảnh đẹp thuộc khu nghỉ dưỡng Shangri-La, cách Kota Kinabalu khoảng 50 phút lái xe.","scene":"s"}'::jsonb),
    ('course', 519, '{"name":"Nexus Golf Resort Karambunai","country":"Malaysia","place":"Kota Kinabalu, Sabah","date":"2025-09-05","lat":6.1,"lng":116.12,"trip":"Sabah, tháng 9/2025","specs":"18 hố, par 72, 6.241 m, CR 72.8, Slope 134","opened":"1996","story":"Hai lần được chọn tổ chức Malaysia Amateur Open, năm 2007 và 2017.","scene":"s"}'::jsonb),
    ('course', 518, '{"name":"Sabah Golf & Country Club","country":"Malaysia","place":"Kota Kinabalu, Sabah","date":"2025-09-04","lat":5.95,"lng":116.09,"trip":"Sabah, tháng 9/2025","specs":"18 hố, par 72, 6.346 m, CR 73.4, Slope 138","designer":"Robert Muir Graves","opened":"1976","story":"Nơi diễn ra Malaysian Amateur Open 2024, có năm golfer trẻ Việt Nam tham gia.","scene":"h"}'::jsonb),
    ('course', 517, '{"name":"Sutera Harbour Golf Country Club","country":"Malaysia","place":"Kota Kinabalu, Sabah","date":"2025-09-03","lat":5.96,"lng":116.05,"trip":"Sabah, tháng 9/2025","specs":"27 hố","designer":"Graham Marsh","story":"Ba đường 9 hố mang tên Lakes, Heritage và Garden.","scene":"s"}'::jsonb),
    ('course', 516, '{"name":"Golfclub Mangfalltal","country":"Đức","place":"Feldkirchen-Westerham","date":"2025-07-16","lat":47.9,"lng":11.85,"trip":"Châu Âu, tháng 6 đến 7/2025","specs":"18 hố, par 72, 6.017 m, CR 70.8, Slope 138","story":"Hầu hết các hố đều nhìn ra dãy Alps. Vòng golf thú vị trước khi chia tay Munich.","scene":"a"}'::jsonb),
    ('course', 515, '{"name":"GolfRange München-Brunnthal","country":"Đức","place":"Brunnthal","date":"2025-07-14","lat":48,"lng":11.68,"trip":"Châu Âu, tháng 6 đến 7/2025","specs":"18 hố, sân ngắn","story":"Một trải nghiệm golf cuối tuần cùng người yêu golf bang Bavaria.","scene":"h"}'::jsonb),
    ('course', 514, '{"name":"Golf Club Olching","country":"Đức","place":"Olching, gần Munich","date":"2025-07-13","lat":48.21,"lng":11.33,"trip":"Châu Âu, tháng 6 đến 7/2025","specs":"18 hố, par 72, 6.527 m, CR 75.3, Slope 138","designer":"J. F. Dudok van Heel, Kurt Rossknecht, Thomas Himmel","story":"Được cải tạo qua từng thời kỳ, từ 1981 đến 2013, để thành sân golf đẹp như hôm nay.","scene":"h"}'::jsonb),
    ('course', 513, '{"name":"Diners CUBO Golf Ljubljana","country":"Slovenia","place":"Gần Ljubljana","date":"2025-07-10","lat":46.14,"lng":14.42,"trip":"Châu Âu, tháng 6 đến 7/2025","specs":"18 hố, par 72, 5.872 m","designer":"Peter Škofic","story":"Sáu hố par 3, sáu hố par 4 và sáu hố par 5.","country_no":69,"scene":"a"}'::jsonb),
    ('course', 512, '{"name":"Riverside Golf Zagreb","country":"Croatia","place":"Zagreb","date":"2025-07-08","lat":45.78,"lng":15.9,"trip":"Châu Âu, tháng 6 đến 7/2025","specs":"27 hố, sân chính 6.415 m, par 72, CR 75.0, Slope 144","designer":"Howard Swan","story":"Trụ sở Hiệp hội Golf Croatia, có 11 hồ nước chờ thử thách golfer.","country_no":68,"scene":"l"}'::jsonb),
    ('course', 511, '{"name":"Krivaja Golf Club","country":"Bosnia và Herzegovina","place":"Zavidovići","date":"2025-07-07","lat":44.4,"lng":18.2,"trip":"Châu Âu, tháng 6 đến 7/2025","story":"Rừng bao quanh, tựa lưng vào dãy Tajan, cách Sarajevo hai giờ lái xe.","country_no":67,"scene":"m"}'::jsonb),
    ('course', 510, '{"name":"Golf Club Ada","country":"Serbia","place":"Belgrade","date":"2025-07-03","lat":44.79,"lng":20.4,"trip":"Châu Âu, tháng 6 đến 7/2025","specs":"9 hố, par 34","story":"Nằm trên bán đảo Ada Ciganlija, mỗi năm có khoảng 70 giải golf.","country_no":66,"scene":"l"}'::jsonb),
    ('course', 509, '{"name":"Golf Soldeu","country":"Andorra","place":"Soldeu","date":"2025-07-01","lat":42.56,"lng":1.67,"trip":"Châu Âu, tháng 6 đến 7/2025","designer":"Jeremy Pern","opened":"2008","story":"Sân golf cao nhất châu Âu, ở độ cao 2.250 m. Muốn lên chơi thường phải đi cáp treo từ thị trấn Soldeu.","country_no":65,"scene":"a"}'::jsonb),
    ('course', 508, '{"name":"Pestana Beloura Golf Course","country":"Bồ Đào Nha","place":"Sintra, Lisbon","date":"2025-06-29","lat":38.76,"lng":-9.37,"trip":"Châu Âu, tháng 6 đến 7/2025","specs":"18 hố, par 72, 5.716 m, CR 70.4, Slope 127","designer":"Rocky Roquemore","opened":"1993","story":"Địa hình bằng phẳng, dễ chơi với mọi trình độ.","scene":"h"}'::jsonb),
    ('course', 507, '{"name":"CampoReal Golf Course","country":"Bồ Đào Nha","place":"Torres Vedras, Lisbon","date":"2025-06-28","lat":39.06,"lng":-9.2,"trip":"Châu Âu, tháng 6 đến 7/2025","specs":"18 hố, par 72","designer":"Donald Steel","opened":"2005","story":"Hai lần là sân thi đấu của Ladies European Tour, năm 2010 và 2011.","scene":"h"}'::jsonb),
    ('course', 505, '{"name":"Royal Nepal Golf Club","country":"Nepal","place":"Kathmandu","date":"2025-04-09","lat":27.7,"lng":85.35,"trip":"Nepal, tháng 4/2025","designer":"Kiran Shumser","opened":"1917","story":"Tình cờ gặp những người bạn golfer mới trong Hiệp hội Golf Nepal, mở ra hy vọng giao lưu giữa golfer hai nước.","scene":"a"}'::jsonb),
    ('course', 504, '{"name":"Gokarna Forest Golf Course","country":"Nepal","place":"Kathmandu","date":"2025-04-07","lat":27.73,"lng":85.4,"trip":"Nepal, tháng 4/2025","specs":"18 hố, par 72, 6.755 yard","designer":"David McLay Kidd","opened":"1999","story":"Giữa rừng cổ thụ hơn 200 tuổi, sau lưng là dãy Himalaya phủ tuyết.","country_no":63,"scene":"a"}'::jsonb),
    ('course', 501, '{"name":"Mount Lawley Golf Club","country":"Úc","place":"Perth","date":"2025-03-28","lat":-31.9,"lng":115.88,"trip":"Úc, tháng 3/2025","specs":"18 hố, par 72, 6.234 m, CR 73, Slope 127","designer":"Michael Coate","opened":"1928","story":"Một trong những sân private cao cấp của Tây Úc, cách trung tâm Perth khoảng 7 km.","scene":"h"}'::jsonb),
    ('course', 500, '{"name":"Mandalay Golf Course","country":"Úc","place":"Beveridge, Melbourne","date":"2025-03-27","lat":-37.47,"lng":144.98,"trip":"Úc, tháng 3/2025","specs":"18 hố, par 72, CR 74, Slope 131","designer":"Peter Thomson","story":"Cột mốc sân thứ 500, sau hành trình qua 62 nước và vùng lãnh thổ của năm châu lục.","scene":"h"}'::jsonb),
    ('moment', 552, '{"type":"event","title":"Đo và đánh giá độ khó sân Núi Cốc","date":"2026-12-21","place":"Hồ Núi Cốc, Thái Nguyên","story":"Đợt đo và đánh giá độ khó sân, chúc mừng tỉnh Thái Nguyên có sân golf thứ hai."}'::jsonb),
    ('moment', 551, '{"type":"event","title":"Học và thi nâng cao đánh giá độ khó sân theo WHS","date":"2026-11-19","place":"Bogor, Indonesia","story":"Học, thi và thực hành ngay tại sân, rồi chơi chính sân West này."}'::jsonb),
    ('moment', 549, '{"type":"heritage","title":"Đền Borobudur","date":"2026-11-12","place":"Magelang, Trung Java","story":"Ngôi đền Phật giáo Đại thừa lớn nhất thế giới, xây vào thế kỷ 8–9, được UNESCO công nhận năm 1991. Hàng triệu khối đá núi lửa ghép khít với nhau mà không dùng vữa."}'::jsonb),
    ('moment', 549, '{"type":"heritage","title":"Đền Pawon","date":"2026-11-20","place":"Magelang, Trung Java","story":"Ngôi đền nhỏ thuộc quần thể di sản Borobudur, được ca ngợi là viên ngọc quý của kiến trúc đền đài Java."}'::jsonb),
    ('moment', 548, '{"type":"heritage","title":"Quần thể đền Sewu","date":"2026-11-14","place":"Klaten, Trung Java","story":"Một trong những di tích Phật giáo Đại thừa lớn và cổ nhất Indonesia, khởi công khoảng năm 782."}'::jsonb),
    ('moment', 548, '{"type":"heritage","title":"Đền Prambanan","date":"2026-11-16","place":"Yogyakarta","story":"Quần thể đền Hindu lớn nhất Indonesia, từ thế kỷ 9, nổi tiếng với những ngọn tháp nhọn vươn cao. UNESCO công nhận năm 1991."}'::jsonb),
    ('moment', 537, '{"type":"heritage","title":"Phố cổ Casco Viejo","date":"2026-05-19","place":"Thành phố Panama","story":"Xây dựng năm 1673, sau khi thành phố cũ bị cướp biển phá hủy. Kiến trúc thuộc địa Tây Ban Nha, các quảng trường và nhà thờ cổ."}'::jsonb),
    ('moment', 537, '{"type":"heritage","title":"Khu di tích Panamá Viejo","date":"2026-05-17","place":"Thành phố Panama","story":"Thành phố Panama đầu tiên, lập năm 1519, bị cướp biển Henry Morgan tấn công và phá hủy năm 1671."}'::jsonb),
    ('moment', 535, '{"type":"heritage","title":"Quả cầu đá của Costa Rica","date":"2026-05-13","place":"San José","story":"Những quả cầu đá của nền văn hóa Diquís, UNESCO công nhận năm 2014. Có quả đường kính hơn 2,5 mét."}'::jsonb),
    ('moment', 535, '{"type":"trip","title":"Làng nghề Sarchí","date":"2026-05-10","place":"Sarchí, Alajuela","story":"Thủ phủ thủ công của Costa Rica, nổi tiếng với những chiếc xe bò sơn màu rực rỡ, di sản phi vật thể từ năm 2005."}'::jsonb),
    ('moment', 535, '{"type":"heritage","title":"Khu bảo tồn Guanacaste","date":"2026-05-09","place":"Guanacaste","story":"Di sản Thế giới từ năm 1999, có rừng khô nhiệt đới hiếm hoi và hệ sinh thái biển, núi lửa."}'::jsonb),
    ('moment', 533, '{"type":"heritage","title":"Vườn quốc gia Everglades","date":"2026-05-02","place":"Homestead, Florida","story":"Vùng hoang dã cận nhiệt đới lớn nhất nước Mỹ, nổi tiếng với “dòng sông cỏ” độc nhất."}'::jsonb),
    ('moment', 530, '{"type":"event","title":"Swing to Kunming 2026","date":"2026-04-13","place":"Côn Minh, Vân Nam","story":"Điểm khởi đầu của chương trình “Swing to the World Series”, một trải nghiệm khó quên với những người tham gia."}'::jsonb),
    ('moment', 529, '{"type":"heritage","title":"Hang động Elephanta","date":"2025-12-02","place":"Vịnh Mumbai","story":"Những đền thờ thần Shiva khắc trong đá trên đảo giữa vịnh, UNESCO công nhận năm 1987."}'::jsonb),
    ('moment', 529, '{"type":"heritage","title":"Nhà ga Chhatrapati Shivaji","date":"2025-12-01","place":"Mumbai","story":"Xây trong mười năm, từ 1878 đến 1888, kiến trúc Gothic phục hưng kết hợp phong cách truyền thống Ấn Độ."}'::jsonb),
    ('moment', 529, '{"type":"heritage","title":"Khu Victorian và Art Deco Mumbai","date":"2025-12-01","place":"Mumbai","story":"Các công trình dọc Marine Drive và Oval Maidan, UNESCO công nhận năm 2018."}'::jsonb),
    ('moment', 527, '{"type":"heritage","title":"Đồi Hoàng gia Ambohimanga","date":"2025-11-22","place":"Antananarivo","story":"Biểu tượng của vương quốc Merina, được bảo tồn hơn 400 năm. UNESCO công nhận năm 2001."}'::jsonb),
    ('moment', 525, '{"type":"heritage","title":"Le Morne Brabant và Aapravasi Ghat","date":"2025-11-19","place":"Mauritius","story":"Ngọn núi từng là pháo đài trú ẩn của những người nô lệ chống lại áp bức, và nơi ghi dấu thời lao động hợp đồng."}'::jsonb),
    ('moment', 514, '{"type":"heritage","title":"Phố cổ Salzburg","date":"2025-07-12","place":"Salzburg, Áo","story":"Quê hương của Mozart, khu phố cổ mang kiến trúc Baroque. UNESCO công nhận năm 1997."}'::jsonb),
    ('moment', 511, '{"type":"heritage","title":"Cầu Mehmed Paša Sokolović","date":"2025-07-05","place":"Višegrad, Bosnia và Herzegovina","story":"Cây cầu đá 11 vòm bắc qua sông Drina, dài 179,5 mét."}'::jsonb),
    ('moment', 509, '{"type":"heritage","title":"Nhà thờ Sagrada Família","date":"2025-07-02","place":"Barcelona, Tây Ban Nha","story":"Kiệt tác của kiến trúc sư Antoni Gaudí."}'::jsonb),
    ('moment', 508, '{"type":"heritage","title":"Tu viện Jerónimos","date":"2025-07-01","place":"Belém, Lisbon","story":"Đỉnh cao của kiến trúc Manueline, xây từ cuối thế kỷ 15."}'::jsonb),
    ('moment', 508, '{"type":"heritage","title":"Cung điện Quốc gia Sintra","date":"2025-06-30","place":"Sintra","story":"Nơi ở của hoàng gia Bồ Đào Nha, dễ nhận ra nhờ hai ống khói hình nón."}'::jsonb),
    ('moment', 507, '{"type":"heritage","title":"Cung điện Mafra","date":"2025-06-30","place":"Mafra","story":"Cung điện và tu viện khởi công năm 1717 dưới thời vua João V."}'::jsonb),
    ('moment', 505, '{"type":"heritage","title":"Phố cổ Patan","date":"2025-04-15","place":"Lalitpur, Nepal","story":"Còn gọi là Lalitpur, thành phố của mỹ thuật, nổi tiếng với Quảng trường Durbar cổ kính."}'::jsonb),
    ('moment', 505, '{"type":"heritage","title":"Bảo tháp Swayambhunath","date":"2025-04-13","place":"Kathmandu","story":"Còn gọi là Chùa Khỉ, mái vòm trắng và ngọn tháp vàng nhìn thấy từ rất xa."}'::jsonb);
end $$;
