-- Phân tích thành tích (Strokes Gained): vòng đấu nhập theo từng cú, gắn với hồ sơ vận động viên.
-- Anh Long 31/12/2026: có công tắc hiển thị. 'beta' = chỉ các mã VNC trong danh sách thử (và admin); 'all' = mọi hồ sơ.
-- Chỉ lưu dữ liệu cú đánh; Strokes Gained tính ở app (src/features/sg/engine.ts), nên đổi mốc không phải tính lại kho.
insert into public.app_settings (key, value, description_vi, description_en, is_public) values
  ('sg.visibility', '"beta"', 'Phân tích thành tích: off (ẩn) / beta (chỉ hồ sơ dùng thử) / all (mọi người)', 'Performance analysis: off / beta (test profiles only) / all', false),
  ('sg.beta_codes', '["077737"]', 'Phân tích thành tích: mã VNC các hồ sơ dùng thử', 'Performance analysis: VNC codes of test profiles', false)
on conflict (org_id, key) do nothing;

create table if not exists public.sg_rounds (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default public.default_org_id() references public.organizations(id),
  student_id uuid not null references public.students(id),
  played_on date not null,
  course text not null default '' check (char_length(course) <= 120),
  tee text not null default '' check (char_length(tee) <= 40),
  kind text not null default 'practice' check (kind in ('practice', 'tournament')),
  -- [{par, len, pos:[{lie,d,pen}], onGreen, fp, putts}] — len, d: yard; fp: feet
  holes jsonb not null check (jsonb_typeof(holes) = 'array' and jsonb_array_length(holes) in (9, 18) and pg_column_size(holes) < 60000),
  note text check (char_length(note) <= 1000),
  created_by uuid default auth.uid(),
  updated_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index if not exists sg_rounds_student on public.sg_rounds (student_id, played_on) where deleted_at is null;

create table if not exists public.sg_goals (
  student_id uuid primary key references public.students(id),
  target_hcp numeric(4,1) not null check (target_hcp between 0 and 54),
  updated_by uuid default auth.uid(),
  updated_at timestamptz not null default now()
);

-- Chỉ đi qua các hàm bên dưới
alter table public.sg_rounds enable row level security;
alter table public.sg_goals enable row level security;
revoke all on public.sg_rounds, public.sg_goals from anon, authenticated;

-- 'edit': admin, người giám hộ có quyền quản lý, chính vận động viên. 'view': người giám hộ khác, và nhân sự khi đã mở cho mọi người.
create or replace function public.sg_access(p_student_id uuid)
returns text language plpgsql stable security definer set search_path = public as $$
declare v_mode text; v_codes jsonb;
begin
  if auth.uid() is null or p_student_id is null then return null; end if;
  if public.is_admin() then return 'edit'; end if;
  select value #>> '{}' into v_mode from public.app_settings where key = 'sg.visibility';
  if v_mode = 'beta' then
    select value into v_codes from public.app_settings where key = 'sg.beta_codes';
    if jsonb_typeof(v_codes) is distinct from 'array' or not exists (
      select 1 from jsonb_array_elements_text(v_codes) c where public.vnc_student_id(c) = p_student_id) then return null; end if;
  elsif v_mode is distinct from 'all' then
    return null;
  end if;
  if public.can_manage_student(p_student_id)
     or exists (select 1 from public.student_accounts a where a.student_id = p_student_id and a.user_id = auth.uid() and a.is_active) then
    return 'edit';
  end if;
  if public.is_guardian_of(p_student_id, false) or (v_mode = 'all' and public.can_staff_view_student(p_student_id)) then return 'view'; end if;
  return null;
end $$;

-- Dữ liệu trang; null = không được dùng (app ẩn hẳn mục này)
create or replace function public.sg_home(p_student_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_id uuid := public.league_current_student(p_student_id); v_access text; v_level int;
begin
  v_access := public.sg_access(v_id);
  if v_access is null then return null; end if;
  begin v_level := public.training_current_level(v_id); exception when others then v_level := null; end;
  return jsonb_build_object(
    'access', v_access,
    'name', (select full_name from public.students where id = v_id),
    'level', v_level,
    'target_hcp', (select target_hcp from public.sg_goals where student_id = v_id),
    'rounds', coalesce((
      select jsonb_agg(jsonb_build_object('id', r.id, 'played_on', r.played_on, 'course', r.course, 'tee', r.tee, 'kind', r.kind,
               'holes', r.holes, 'note', r.note) order by r.played_on, r.created_at)
      from public.sg_rounds r
      where r.deleted_at is null and (r.student_id = v_id
        or (r.student_id in (select s.id from public.students s where s.merged_into_student_id is not null)
            and public.league_current_student(r.student_id) = v_id))
    ), '[]'::jsonb));
end $$;

-- Thêm hoặc sửa một vòng. App tự đặt id nên gửi lại khi mạng chập chờn không tạo vòng trùng.
create or replace function public.sg_round_save(p_student_id uuid, p_round jsonb)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_student uuid := public.league_current_student(p_student_id); v_id uuid := (p_round ->> 'id')::uuid; v_date date := (p_round ->> 'played_on')::date; v_done uuid;
begin
  if public.sg_access(v_student) is distinct from 'edit' then raise exception 'not_allowed' using errcode = 'insufficient_privilege'; end if;
  if v_id is null or v_date is null or v_date < '2000-01-01' or v_date > current_date + 1 then
    raise exception 'invalid_round' using errcode = 'check_violation';
  end if;
  insert into public.sg_rounds as r (id, student_id, played_on, course, tee, kind, holes, note)
  values (v_id, v_student, v_date, btrim(coalesce(p_round ->> 'course', '')), btrim(coalesce(p_round ->> 'tee', '')),
          coalesce(p_round ->> 'kind', 'practice'), p_round -> 'holes', nullif(btrim(p_round ->> 'note'), ''))
  on conflict (id) do update set played_on = excluded.played_on, course = excluded.course, tee = excluded.tee, kind = excluded.kind,
    holes = excluded.holes, note = excluded.note, updated_by = auth.uid(), updated_at = now()
  where r.deleted_at is null and public.league_current_student(r.student_id) = v_student
  returning r.id into v_done;
  if v_done is null then raise exception 'not_allowed' using errcode = 'insufficient_privilege'; end if;
  return v_done;
end $$;

create or replace function public.sg_round_delete(p_round_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_student uuid;
begin
  select public.league_current_student(student_id) into v_student from public.sg_rounds where id = p_round_id and deleted_at is null;
  if public.sg_access(v_student) is distinct from 'edit' then raise exception 'not_allowed' using errcode = 'insufficient_privilege'; end if;
  update public.sg_rounds set deleted_at = now(), updated_by = auth.uid() where id = p_round_id;
end $$;

create or replace function public.sg_goal_set(p_student_id uuid, p_target numeric)
returns void language plpgsql security definer set search_path = public as $$
declare v_student uuid := public.league_current_student(p_student_id);
begin
  if public.sg_access(v_student) is distinct from 'edit' then raise exception 'not_allowed' using errcode = 'insufficient_privilege'; end if;
  insert into public.sg_goals (student_id, target_hcp) values (v_student, p_target)
  on conflict (student_id) do update set target_hcp = excluded.target_hcp, updated_by = auth.uid(), updated_at = now();
end $$;

do $$
begin
  revoke execute on function public.sg_access(uuid), public.sg_home(uuid), public.sg_round_save(uuid, jsonb),
    public.sg_round_delete(uuid), public.sg_goal_set(uuid, numeric) from public, anon, authenticated;
  grant execute on function public.sg_home(uuid), public.sg_round_save(uuid, jsonb),
    public.sg_round_delete(uuid), public.sg_goal_set(uuid, numeric) to authenticated;
end $$;
