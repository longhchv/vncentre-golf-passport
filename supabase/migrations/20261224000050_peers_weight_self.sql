-- Anh Long, 24/12/2026: tài khoản cá nhân của học sinh cũng xem và nhập được cân nặng của mình. HLV vẫn không thấy.
-- self_view: người xem là chính bạn đó (màn hình dùng lời nhẹ hơn).
create or replace function public.peers_access(p_student_id uuid)
returns table (can_view boolean, can_edit boolean, see_weight boolean)
language sql stable security definer set search_path = public as $$
  with v as (
    select exists (
      select 1 from public.student_guardians sg join public.guardians g on g.id = sg.guardian_id
      where sg.student_id = p_student_id and g.user_id = auth.uid() and sg.status = 'active' and sg.deleted_at is null and g.deleted_at is null
    ) or coalesce(public.my_student_id() = p_student_id, false) as ok
  )
  select v.ok, public.can_manage_student(p_student_id) or public.training_is_self_student(p_student_id), v.ok from v
$$;
create or replace function public.peers_get(p_student_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare a record; s record;
begin
  select * into a from public.peers_access(p_student_id);
  if not a.can_view then raise exception 'forbidden' using errcode = '42501'; end if;
  select full_name, date_of_birth, birth_year, gender into s from public.students where id = p_student_id and deleted_at is null;
  return jsonb_build_object('name', s.full_name, 'date_of_birth', s.date_of_birth, 'birth_year', s.birth_year, 'gender', s.gender,
    'can_edit', a.can_edit, 'see_weight', a.see_weight, 'self_view', a.can_view and not exists (
      select 1 from public.student_guardians sg join public.guardians g on g.id = sg.guardian_id
      where sg.student_id = p_student_id and g.user_id = auth.uid() and sg.status = 'active' and sg.deleted_at is null and g.deleted_at is null and sg.relationship is distinct from 'self'),
    'height_cm', (select height_cm from public.body_measurements where student_id = p_student_id and height_cm is not null order by measured_on desc limit 1),
    'height_on', (select measured_on from public.body_measurements where student_id = p_student_id and height_cm is not null order by measured_on desc limit 1),
    'weight_kg', case when a.see_weight then (select weight_kg from public.body_measurements where student_id = p_student_id and weight_kg is not null order by measured_on desc limit 1) end,
    'clubs', coalesce((select jsonb_object_agg(x.club_code, x.y) from (
        select distinct on (c.club_code) c.club_code, coalesce(c.total_yards, c.carry_yards + case when c.club_code = 'dr' then 20 else 0 end) as y
        from public.club_distances c where c.student_id = p_student_id and c.deleted_at is null
        order by c.club_code, c.measured_on desc, c.created_at desc) x), '{}'));
end $$;
