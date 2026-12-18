-- Trang học viên: hành trình của chính mình (điểm danh, đánh giá, chứng nhận, hồ sơ HLV).
-- Không trả điểm số và nhận xét của Tutor, chỉ trạng thái.
create or replace function public.cgi_my_progress(p_course text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare r public.cgi_teacher_regs; s public.cgi_scores; a jsonb; c record;
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  select * into r from public.cgi_teacher_regs where user_id = auth.uid() and course = p_course and status <> 'cancelled';
  if r.id is null then return null; end if;
  select coalesce(jsonb_agg(jsonb_build_object('session', t.session, 'in', t.scanned_at is not null, 'left', t.left_at is not null) order by t.session), '[]'::jsonb)
    into a from public.cgi_attendance t where t.reg_id = r.id;
  select * into s from public.cgi_scores where reg_id = r.id;
  select status, slug into c from public.coach_site_applications where user_id = auth.uid()
   order by case status when 'approved' then 0 when 'pending' then 1 else 2 end, created_at desc limit 1;
  return jsonb_build_object('status', r.status, 'cert_url', r.cert_url, 'attendance', a,
    'assessed', s.reg_id is not null and (s.result is not null or s.score is not null), 'result', s.result,
    'coach_status', c.status, 'coach_slug', c.slug);
end $$;
revoke all on function public.cgi_my_progress(text) from public, anon;
grant execute on function public.cgi_my_progress(text) to authenticated;
