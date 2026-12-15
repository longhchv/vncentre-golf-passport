-- Khoá CGI: trang ban tổ chức (tổng quan), thông báo cho học viên (trên trang + email), phiếu đánh giá cuối khoá,
-- thông tin buổi học (địa điểm, giờ) hiện trong tài khoản học viên.

alter table public.cgi_prep_courses add column if not exists venue text not null default '';
alter table public.cgi_prep_courses add column if not exists schedule text not null default '';
update public.cgi_prep_courses set venue = 'Trường Tiểu học Kim Liên A, Hà Nội' where course = 'cgi05' and venue = '';

create table if not exists public.cgi_notices (
  id         uuid primary key default gen_random_uuid(),
  course     text not null,
  title      text not null check (char_length(title) between 1 and 200),
  body       text not null default '' check (char_length(body) <= 4000),
  created_by text,
  created_at timestamptz not null default now(),
  emailed_at timestamptz,
  emailed_count int not null default 0
);
create index if not exists cgi_notices_course on public.cgi_notices (course, created_at desc);

create table if not exists public.cgi_feedback (
  reg_id     uuid primary key references public.cgi_teacher_regs (id) on delete cascade,
  course     text not null,
  ratings    jsonb not null default '{}'::jsonb check (jsonb_typeof(ratings) = 'object'),
  comments   text not null default '' check (char_length(comments) <= 4000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.cgi_notices enable row level security;
alter table public.cgi_feedback enable row level security;
revoke all on public.cgi_notices from anon, authenticated;
revoke all on public.cgi_feedback from anon, authenticated;

-- Thông tin khoá cho học viên đã đăng ký: tên, ngày, địa điểm, giờ học, thông báo
create or replace function public.cgi_course_for_me(p_course text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  if not exists (select 1 from public.cgi_teacher_regs where user_id = auth.uid() and course = p_course and status <> 'cancelled')
     and not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return jsonb_build_object(
    'course', (select jsonb_build_object('label', label, 'start_date', start_date, 'venue', venue, 'schedule', schedule)
                 from public.cgi_prep_courses where course = p_course),
    'notices', coalesce((select jsonb_agg(jsonb_build_object('id', n.id, 'title', n.title, 'body', n.body, 'created_at', n.created_at)
                 order by n.created_at desc) from public.cgi_notices n where n.course = p_course), '[]'::jsonb),
    'feedback', (select jsonb_build_object('ratings', f.ratings, 'comments', f.comments, 'updated_at', f.updated_at)
                   from public.cgi_feedback f join public.cgi_teacher_regs g on g.id = f.reg_id
                  where g.user_id = auth.uid() and g.course = p_course));
end $$;

create or replace function public.cgi_feedback_submit(p_course text, p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_teacher_regs; v_r jsonb := '{}'::jsonb; k text; v int;
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into r from public.cgi_teacher_regs where user_id = auth.uid() and course = p_course and status <> 'cancelled';
  if r.id is null then raise exception 'not_registered' using errcode = 'P0002'; end if;
  for k in select jsonb_object_keys(coalesce(p -> 'ratings', '{}'::jsonb)) loop
    if k not in ('overall', 'content', 'tutors', 'practice', 'materials', 'venue', 'recommend') then continue; end if;
    v := nullif(p -> 'ratings' ->> k, '')::int;
    if v between 1 and 5 then v_r := v_r || jsonb_build_object(k, v); end if;
  end loop;
  insert into public.cgi_feedback (reg_id, course, ratings, comments)
  values (r.id, p_course, v_r, left(coalesce(p ->> 'comments', ''), 4000))
  on conflict (reg_id) do update set ratings = excluded.ratings, comments = excluded.comments, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.cgi_notice_post(p_course text, p_title text, p_body text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare n public.cgi_notices;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  insert into public.cgi_notices (course, title, body, created_by)
  values (p_course, left(btrim(p_title), 200), left(coalesce(p_body, ''), 4000), public.cgi_tutor_name())
  returning * into n;
  return to_jsonb(n);
end $$;

create or replace function public.cgi_notice_delete(p_id uuid)
returns boolean language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  delete from public.cgi_notices where id = p_id;
  return found;
end $$;

create or replace function public.cgi_course_info_set(p_course text, p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare c public.cgi_prep_courses;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.cgi_prep_courses set
    venue = case when p ? 'venue' then left(coalesce(p ->> 'venue', ''), 300) else venue end,
    schedule = case when p ? 'schedule' then left(coalesce(p ->> 'schedule', ''), 1000) else schedule end,
    start_date = case when p ? 'start_date' then nullif(p ->> 'start_date', '')::date else start_date end,
    updated_at = now(), updated_by = public.cgi_tutor_name()
   where course = p_course returning * into c;
  if c.course is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  return to_jsonb(c);
end $$;

-- Tổng quan cho ban tổ chức
create or replace function public.cgi_staff_overview(p_course text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  with g as (select * from public.cgi_teacher_regs where course = p_course and status <> 'cancelled'),
  att as (select a.reg_id, count(*) filter (where a.scanned_at is not null) as n_in,
                 count(*) filter (where a.left_at is not null) as n_left
            from public.cgi_attendance a join g on g.id = a.reg_id group by a.reg_id),
  per as (select g.id, coalesce(att.n_in, 0) as n_in, coalesce(att.n_left, 0) as n_left, s.result, s.score, g.status
            from g left join att on att.reg_id = g.id left join public.cgi_scores s on s.reg_id = g.id)
  select jsonb_build_object(
    'course', (select jsonb_build_object('label', label, 'start_date', start_date, 'venue', venue, 'schedule', schedule)
                 from public.cgi_prep_courses where course = p_course),
    'registered', (select count(*) from g),
    'with_photo', (select count(*) from g where photo_path is not null),
    'sessions', (select coalesce(jsonb_object_agg(x.session, x.n), '{}'::jsonb) from (
                   select a.session, count(*) n from public.cgi_attendance a join g on g.id = a.reg_id
                    where a.scanned_at is not null group by a.session) x),
    'left_early', (select count(*) from per where n_left > 0),
    'full', (select count(*) from per where n_in = 4 and n_left = 0),
    'scored', (select count(*) from per where result is not null),
    'passed', (select count(*) from per where result = 'pass'),
    'eligible', (select count(*) from per where n_in = 4 and n_left = 0 and result = 'pass'),
    'certified', (select count(*) from g where status = 'certified'),
    'eligible_list', coalesce((select jsonb_agg(jsonb_build_object('reg_id', g.id, 'full_name', g.full_name, 'school', g.school,
                       'status', g.status, 'score', per.score) order by g.full_name)
                     from per join g on g.id = per.id where per.n_in = 4 and per.n_left = 0 and per.result = 'pass'), '[]'::jsonb),
    'feedback', (select jsonb_build_object('count', count(*),
                   'avg', (select coalesce(jsonb_object_agg(k, round(a, 2)), '{}'::jsonb) from (
                             select e.key k, avg(e.value::int) a from public.cgi_feedback f2, jsonb_each_text(f2.ratings) e
                              where f2.course = p_course group by e.key) z))
                   from public.cgi_feedback f where f.course = p_course),
    'notices', coalesce((select jsonb_agg(to_jsonb(n) order by n.created_at desc) from public.cgi_notices n where n.course = p_course), '[]'::jsonb),
    'contacts', coalesce((select jsonb_agg(jsonb_build_object('full_name', g.full_name, 'phone', g.phone, 'email', g.email, 'school', g.school)
                   order by g.full_name) from g), '[]'::jsonb)
  ) into v;
  return v;
end $$;

create or replace function public.cgi_staff_feedback_list(p_course text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('full_name', g.full_name, 'school', g.school, 'ratings', f.ratings,
           'comments', f.comments, 'updated_at', f.updated_at) order by f.updated_at desc)
     from public.cgi_feedback f join public.cgi_teacher_regs g on g.id = f.reg_id where f.course = p_course), '[]'::jsonb);
end $$;

do $$
declare f text;
begin
  foreach f in array array['public.cgi_course_for_me(text)', 'public.cgi_feedback_submit(text, jsonb)', 'public.cgi_notice_post(text, text, text)',
                           'public.cgi_notice_delete(uuid)', 'public.cgi_course_info_set(text, jsonb)', 'public.cgi_staff_overview(text)',
                           'public.cgi_staff_feedback_list(text)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
