-- Cổng cls-bridge, việc thứ hai: trả "mốc golf" cho web "Lãnh sự – Hành trình ký ức" (cls.vncentre.net).
-- Spec 34. Web Lãnh sự gửi mã VNC + họ tên của các nhân vật; Golf Passport trả các mốc đã được xác nhận
-- (giải đấu, chứng chỉ, lên level, khoá học, sự kiện) để web Lãnh sự tự thêm vào "Dòng thời gian cuộc đời".
--
-- Giới hạn để không lộ dữ liệu của người khác:
--   * chỉ hồ sơ người lớn tự chơi (có liên kết 'self' còn hiệu lực), không bao giờ trả hồ sơ trẻ em;
--   * họ tên gửi sang phải khớp họ tên trên Golf Passport (so bỏ dấu, bỏ khoảng trắng thừa);
--   * chỉ dữ liệu đã duyệt / đã hoàn thành; học viên ẩn tên trên bảng giải (league_name_hidden) thì không trả giải đấu;
--   * hàm chỉ service_role gọi được (qua Edge Function cls-bridge, khoá CLS_API_KEY).

-- p: { people: [ { code: 'VNC-…', full_name: '…' }, … ] }   (tối đa 100 người)
-- Trả về: { result: 'ok', people: [ { code, status: 'ok' | 'not_found' | 'not_adult' | 'name_mismatch', items: [ … ] } ] }
--   mỗi item: { ref, kind, title, year, date, place, detail }
--   kind theo khuôn mốc bên web Lãnh sự: giai_dau | hoc_tap | khen_thuong | chuong_trinh
create or replace function public.cls_timeline(p jsonb)
returns jsonb language plpgsql stable security definer set search_path = public, extensions as $$
declare
  v_item jsonb;
  v_code text;
  v_name text;
  v_st public.students;
  v_out jsonb := '[]'::jsonb;
  v_items jsonb;
  v_n int := 0;
begin
  if jsonb_typeof(p -> 'people') is distinct from 'array' then
    return jsonb_build_object('result', 'error', 'error', 'people_required');
  end if;
  for v_item in select value from jsonb_array_elements(p -> 'people') loop
    v_n := v_n + 1;
    exit when v_n > 100;
    v_code := upper(btrim(coalesce(v_item ->> 'code', '')));
    v_name := public.normalize_name(v_item ->> 'full_name');
    select * into v_st from public.students s where upper(s.student_code) = v_code and s.deleted_at is null;
    -- hồ sơ đã gộp: theo về hồ sơ còn lại
    if v_st.id is not null and v_st.merged_into_student_id is not null then
      select * into v_st from public.students s where s.id = v_st.merged_into_student_id and s.deleted_at is null;
    end if;
    if v_st.id is null then
      v_out := v_out || jsonb_build_array(jsonb_build_object('code', v_code, 'status', 'not_found', 'items', '[]'::jsonb));
      continue;
    end if;
    if not exists (select 1 from public.student_guardians sg
                   where sg.student_id = v_st.id and sg.relationship = 'self' and sg.deleted_at is null and sg.status = 'active') then
      v_out := v_out || jsonb_build_array(jsonb_build_object('code', v_code, 'status', 'not_adult', 'items', '[]'::jsonb));
      continue;
    end if;
    if v_name = '' or v_name <> public.normalize_name(v_st.full_name) then
      v_out := v_out || jsonb_build_array(jsonb_build_object('code', v_code, 'status', 'name_mismatch', 'items', '[]'::jsonb));
      continue;
    end if;

    select coalesce(jsonb_agg(x order by x ->> 'date' nulls last), '[]'::jsonb) into v_items from (
      -- giải đấu (đã có kết quả, chưa xoá; học viên không ẩn tên)
      select jsonb_build_object(
        'ref', 'tr:' || tr.id, 'kind', 'giai_dau',
        'title', ts.name_vi || ' – Chặng ' || t.stage_no || coalesce(' (' || se.name_vi || ')', ''),
        'year', extract(year from t.played_on)::int, 'date', t.played_on, 'place', coalesce(t.venue, ''),
        'detail', concat_ws(' · ',
          nullif(tr.group_name, ''),
          nullif(tr.rank_title_raw, ''),
          case when tr.to_par is null then null when tr.to_par > 0 then '+' || tr.to_par when tr.to_par = 0 then 'E (par)' else tr.to_par::text end,
          nullif(tr.culture_award_raw, ''))) as x
      from public.tournament_results tr
      join public.tournaments t on t.id = tr.tournament_id and t.deleted_at is null
      join public.tournament_series ts on ts.id = t.series_id
      left join public.seasons se on se.id = t.season_id
      where tr.student_id = v_st.id and not v_st.league_name_hidden
      union all
      -- chứng chỉ còn hiệu lực
      select jsonb_build_object(
        'ref', 'ce:' || c.id,
        'kind', case c.type when 'tournament' then 'giai_dau' else 'hoc_tap' end,
        'title', coalesce(nullif(c.title_vi, ''), nullif(c.title_en, ''), 'Chứng chỉ Golf Passport'),
        'year', extract(year from c.issued_at)::int, 'date', c.issued_at, 'place', '',
        'detail', 'Chứng chỉ' || coalesce(' số ' || c.verify_code, ''))
      from public.certificates c
      where c.student_id = v_st.id and c.status = 'valid'
      union all
      -- hoàn thành level (đã duyệt)
      select jsonb_build_object(
        'ref', 'lv:' || lr.id, 'kind', 'hoc_tap',
        'title', 'Hoàn thành Level ' || l.number || ' – ' || l.name_vi,
        'year', extract(year from lr.completed_at)::int, 'date', lr.completed_at, 'place', '',
        'detail', coalesce(pr.name_vi, ''))
      from public.level_records lr
      join public.levels l on l.id = lr.level_id
      left join public.programs pr on pr.id = l.program_id
      where lr.student_id = v_st.id and lr.status = 'completed' and lr.approval_status = 'approved' and lr.completed_at is not null
      union all
      -- khoá học đã duyệt
      select jsonb_build_object(
        'ref', 'ch:' || ch.id, 'kind', 'hoc_tap',
        'title', ch.course_name,
        'year', nullif(substring(coalesce(ch.academic_year_text, '') from '(\d{4})'), '')::int,
        'date', null, 'place', coalesce(sc.name, ch.school_name_text, ''),
        'detail', concat_ws(' · ', nullif(ch.academic_year_text, ''), case when ch.sessions_count > 0 then ch.sessions_count || ' buổi' end))
      from public.course_history ch
      left join public.schools sc on sc.id = ch.school_id
      where ch.student_id = v_st.id and ch.status = 'approved' and ch.deleted_at is null
      union all
      -- sự kiện trải nghiệm đã hoàn thành
      select jsonb_build_object(
        'ref', 'ev:' || ep.id, 'kind', 'chuong_trinh',
        'title', e.name_vi,
        'year', extract(year from e.event_date)::int, 'date', e.event_date, 'place', coalesce(e.venue, ''),
        'detail', 'Hoàn thành sự kiện')
      from public.event_participations ep
      join public.events e on e.id = ep.event_id
      where ep.student_id = v_st.id and ep.completion_status = 'completed'
    ) q;

    v_out := v_out || jsonb_build_array(jsonb_build_object('code', v_code, 'status', 'ok', 'items', v_items));
  end loop;
  return jsonb_build_object('result', 'ok', 'people', v_out);
end $$;

revoke execute on function public.cls_timeline(jsonb) from public, anon, authenticated;
grant execute on function public.cls_timeline(jsonb) to service_role;
