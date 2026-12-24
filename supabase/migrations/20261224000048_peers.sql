-- So với bạn cùng tuổi (anh Long, 24/12/2026): lưu chiều cao, cân nặng; đọc và ghi kèm quãng từng gậy (bảng club_distances sẵn có).
-- Chỉ gia đình và chính bạn đó đọc được, HLV không thấy. Cân nặng chỉ trả cho người giám hộ (hoặc chính mình khi từ 18 tuổi).
create table if not exists public.body_measurements (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default public.default_org_id() references public.organizations(id),
  student_id uuid not null references public.students(id),
  height_cm numeric(4,1) check (height_cm between 80 and 230),
  weight_kg numeric(4,1) check (weight_kg between 10 and 200),
  measured_on date not null default public.vn_today(),
  updated_by uuid default auth.uid(),
  updated_at timestamptz not null default now(),
  unique (student_id, measured_on),
  check (height_cm is not null or weight_kg is not null)
);
alter table public.body_measurements enable row level security;
revoke all on public.body_measurements from anon, authenticated;

create or replace function public.peers_access(p_student_id uuid)
returns table (can_view boolean, can_edit boolean, see_weight boolean)
language sql stable security definer set search_path = public as $$
  with link as (
    select sg.relationship = 'self' as is_self from public.student_guardians sg join public.guardians g on g.id = sg.guardian_id
    where sg.student_id = p_student_id and g.user_id = auth.uid() and sg.status = 'active' and sg.deleted_at is null and g.deleted_at is null
  )
  select exists (select 1 from link) or coalesce(public.my_student_id() = p_student_id, false),
         public.can_manage_student(p_student_id) or public.training_is_self_student(p_student_id),
         exists (select 1 from link where is_self is not true)
           or (coalesce(public.training_student_age(p_student_id), 0) >= 18 and (exists (select 1 from link) or coalesce(public.my_student_id() = p_student_id, false)))
$$;

create or replace function public.peers_get(p_student_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare a record; s record;
begin
  select * into a from public.peers_access(p_student_id);
  if not a.can_view then raise exception 'forbidden' using errcode = '42501'; end if;
  select full_name, date_of_birth, birth_year, gender into s from public.students where id = p_student_id and deleted_at is null;
  return jsonb_build_object('name', s.full_name, 'date_of_birth', s.date_of_birth, 'birth_year', s.birth_year, 'gender', s.gender,
    'can_edit', a.can_edit, 'see_weight', a.see_weight,
    'height_cm', (select height_cm from public.body_measurements where student_id = p_student_id and height_cm is not null order by measured_on desc limit 1),
    'height_on', (select measured_on from public.body_measurements where student_id = p_student_id and height_cm is not null order by measured_on desc limit 1),
    'weight_kg', case when a.see_weight then (select weight_kg from public.body_measurements where student_id = p_student_id and weight_kg is not null order by measured_on desc limit 1) end,
    'clubs', coalesce((select jsonb_object_agg(x.club_code, x.y) from (
        select distinct on (c.club_code) c.club_code, coalesce(c.total_yards, c.carry_yards + case when c.club_code = 'dr' then 20 else 0 end) as y
        from public.club_distances c where c.student_id = p_student_id and c.deleted_at is null
        order by c.club_code, c.measured_on desc, c.created_at desc) x), '{}'));
end $$;

create or replace function public.peers_set(p_student_id uuid, p_height_cm numeric default null, p_weight_kg numeric default null, p_clubs jsonb default '{}')
returns void language plpgsql volatile security definer set search_path = public as $$
declare a record; k text; v text;
begin
  select * into a from public.peers_access(p_student_id);
  if not a.can_view or not a.can_edit or (p_weight_kg is not null and not a.see_weight) then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_height_cm is not null or p_weight_kg is not null then
    insert into public.body_measurements (student_id, height_cm, weight_kg, updated_by) values (p_student_id, p_height_cm, p_weight_kg, auth.uid())
    on conflict (student_id, measured_on) do update
    set height_cm = coalesce(excluded.height_cm, body_measurements.height_cm), weight_kg = coalesce(excluded.weight_kg, body_measurements.weight_kg),
        updated_by = excluded.updated_by, updated_at = now();
  end if;
  for k, v in select * from jsonb_each_text(coalesce(p_clubs, '{}')) loop
    if v !~ '^\d{1,3}$' then raise exception 'invalid_distance' using errcode = '22023'; end if;
    insert into public.club_distances (student_id, club_code, total_yards) values (p_student_id, k, v::int);
  end loop;
end $$;
do $$
begin
  revoke execute on function public.peers_access(uuid) from public, anon, authenticated;
  revoke execute on function public.peers_get(uuid) from public, anon;
  revoke execute on function public.peers_set(uuid, numeric, numeric, jsonb) from public, anon;
  grant execute on function public.peers_get(uuid) to authenticated;
  grant execute on function public.peers_set(uuid, numeric, numeric, jsonb) to authenticated;
end $$;
