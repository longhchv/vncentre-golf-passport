-- Lịch thi đấu riêng của từng bạn và mục tiêu cho mỗi giải (anh Long, 24/12/2026).
create table if not exists public.compete_schedule (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default public.default_org_id() references public.organizations(id),
  student_id uuid not null references public.students(id),
  event_name text not null check (char_length(btrim(event_name)) between 2 and 160),
  event_date date not null,
  place text check (char_length(place) <= 200),
  goal_score int check (goal_score between 18 and 200),   -- gậy mỗi vòng
  goal_rank int check (goal_rank between 1 and 200),      -- vào top mấy
  goal_note text check (char_length(goal_note) <= 300),   -- muốn làm tốt điều gì
  updated_by uuid default auth.uid(),
  updated_at timestamptz not null default now(),
  unique (student_id, event_name, event_date)
);
alter table public.compete_schedule enable row level security;
revoke all on public.compete_schedule from anon, authenticated;
grant select on public.compete_schedule to authenticated;
drop policy if exists compete_schedule_read on public.compete_schedule;
create policy compete_schedule_read on public.compete_schedule for select to authenticated
  using (public.is_admin() or coalesce(public.training_can_view(student_id), false));

create or replace function public.compete_schedule_set(p_student_id uuid, p_event_name text, p_event_date date, p_place text default null,
  p_goal_score int default null, p_goal_rank int default null, p_goal_note text default null)
returns uuid language plpgsql volatile security definer set search_path = public as $$
declare v_id uuid;
begin
  if not public.training_keep_can_edit(p_student_id) then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_event_date < public.vn_today() then raise exception 'event_in_past' using errcode = '22023'; end if;
  if (select count(*) from public.compete_schedule where student_id = p_student_id and event_date >= public.vn_today()) >= 60 then
    raise exception 'too_many' using errcode = '22023';
  end if;
  insert into public.compete_schedule (student_id, event_name, event_date, place, goal_score, goal_rank, goal_note, updated_by)
  values (p_student_id, btrim(p_event_name), p_event_date, left(nullif(btrim(coalesce(p_place, '')), ''), 200), p_goal_score, p_goal_rank,
          nullif(btrim(coalesce(p_goal_note, '')), ''), auth.uid())
  on conflict (student_id, event_name, event_date) do update
  set place = coalesce(excluded.place, compete_schedule.place), goal_score = excluded.goal_score, goal_rank = excluded.goal_rank,
      goal_note = excluded.goal_note, updated_by = excluded.updated_by, updated_at = now()
  returning id into v_id;
  return v_id;
end $$;

create or replace function public.compete_schedule_remove(p_id uuid)
returns void language plpgsql volatile security definer set search_path = public as $$
declare v_student uuid := (select student_id from public.compete_schedule where id = p_id);
begin
  if v_student is null then return; end if;
  if not public.training_keep_can_edit(v_student) then raise exception 'forbidden' using errcode = '42501'; end if;
  delete from public.compete_schedule where id = p_id;
end $$;
do $$
begin
  revoke execute on function public.compete_schedule_set(uuid, text, date, text, int, int, text) from public, anon;
  grant execute on function public.compete_schedule_set(uuid, text, date, text, int, int, text) to authenticated;
  revoke execute on function public.compete_schedule_remove(uuid) from public, anon;
  grant execute on function public.compete_schedule_remove(uuid) to authenticated;
end $$;
