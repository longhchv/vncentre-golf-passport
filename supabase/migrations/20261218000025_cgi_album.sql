-- Ảnh và video khoá học: ban tổ chức dán link album (Drive, Facebook, YouTube…), học viên thấy trên trang của mình.
alter table public.cgi_prep_courses add column if not exists album jsonb not null default '[]'::jsonb;

create or replace function public.cgi_course_for_me(p_course text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  if not exists (select 1 from public.cgi_teacher_regs where user_id = auth.uid() and course = p_course and status <> 'cancelled')
     and not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return jsonb_build_object(
    'course', (select jsonb_build_object('label', label, 'start_date', start_date, 'venue', venue, 'schedule', schedule, 'album', album)
                 from public.cgi_prep_courses where course = p_course),
    'notices', coalesce((select jsonb_agg(jsonb_build_object('id', n.id, 'title', n.title, 'body', n.body, 'created_at', n.created_at)
                 order by n.created_at desc) from public.cgi_notices n where n.course = p_course), '[]'::jsonb),
    'feedback', (select jsonb_build_object('ratings', f.ratings, 'comments', f.comments, 'updated_at', f.updated_at)
                   from public.cgi_feedback f join public.cgi_teacher_regs g on g.id = f.reg_id
                  where g.user_id = auth.uid() and g.course = p_course));
end $$;

-- p_items: [{"title": "...", "url": "https://..."}], tối đa 20 mục. Thay toàn bộ danh sách.
create or replace function public.cgi_course_album_set(p_course text, p_items jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v jsonb := '[]'::jsonb; it jsonb; t text; u text;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  if jsonb_typeof(coalesce(p_items, '[]'::jsonb)) <> 'array' then raise exception 'bad_items' using errcode = '22023'; end if;
  for it in select * from jsonb_array_elements(coalesce(p_items, '[]'::jsonb)) loop
    t := left(btrim(coalesce(it ->> 'title', '')), 120); u := btrim(coalesce(it ->> 'url', ''));
    if u = '' then continue; end if;
    if u !~ '^https://[^\s]+$' or char_length(u) > 600 then raise exception 'bad_url' using errcode = '22023'; end if;
    v := v || jsonb_build_array(jsonb_build_object('title', coalesce(nullif(t, ''), 'Album'), 'url', u));
  end loop;
  if jsonb_array_length(v) > 20 then raise exception 'too_many' using errcode = '22023'; end if;
  update public.cgi_prep_courses set album = v, updated_at = now(), updated_by = public.cgi_tutor_name() where course = p_course;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  return v;
end $$;
revoke all on function public.cgi_course_album_set(text, jsonb) from public, anon;
grant execute on function public.cgi_course_album_set(text, jsonb) to authenticated;
