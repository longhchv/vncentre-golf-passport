-- Đường ra sân cho bạn mới chơi (anh Long, 24/12/2026): lưu bậc cao nhất đã đạt (0–7).
create table if not exists public.course_steps (
  student_id uuid primary key references public.students(id),
  org_id uuid not null default public.default_org_id() references public.organizations(id),
  step int not null check (step between 0 and 7),
  updated_by uuid default auth.uid(),
  updated_at timestamptz not null default now()
);
alter table public.course_steps enable row level security;
revoke all on public.course_steps from anon, authenticated;

create or replace function public.course_step_get(p_student_id uuid)
returns int language plpgsql stable security definer set search_path = public as $$
begin
  if not (select can_view from public.peers_access(p_student_id)) then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select step from public.course_steps where student_id = p_student_id), 0);
end $$;
create or replace function public.course_step_set(p_student_id uuid, p_step int)
returns void language plpgsql volatile security definer set search_path = public as $$
begin
  if not (select can_view and can_edit from public.peers_access(p_student_id)) then raise exception 'forbidden' using errcode = '42501'; end if;
  insert into public.course_steps (student_id, step, updated_by) values (p_student_id, p_step, auth.uid())
  on conflict (student_id) do update set step = excluded.step, updated_by = excluded.updated_by, updated_at = now();
end $$;
do $$
begin
  revoke execute on function public.course_step_get(uuid) from public, anon;
  revoke execute on function public.course_step_set(uuid, int) from public, anon;
  grant execute on function public.course_step_get(uuid) to authenticated;
  grant execute on function public.course_step_set(uuid, int) to authenticated;
end $$;
