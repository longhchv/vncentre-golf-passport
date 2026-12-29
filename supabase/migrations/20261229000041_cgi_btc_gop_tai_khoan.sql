-- Gộp tài khoản trùng trong ban tổ chức CGI: giữ tài khoản email làm chính,
-- lấy họ tên và ảnh từ mã cũ, rồi bỏ mã cũ khỏi danh sách ban tổ chức (tài khoản cũ không xoá).
do $$
declare m record; v_uid uuid; v_name text; v_photo text;
begin
  for m in select * from (values ('VNC-001886', 'VNC-035283'), ('VNC-001738', 'VNC-084886'), ('VNC-001741', 'VNC-006608')) t(old_code, new_code) loop
    select gu.user_id into v_uid from public.students st
      join public.student_guardians sg on sg.student_id = st.id and sg.relationship = 'self' and sg.deleted_at is null
      join public.guardians gu on gu.id = sg.guardian_id and gu.user_id is not null
     where upper(st.student_code) = m.new_code and st.deleted_at is null limit 1;
    select st.full_name into v_name from public.students st where upper(st.student_code) = m.old_code and st.deleted_at is null limit 1;
    if v_uid is not null and nullif(btrim(coalesce(v_name, '')), '') is not null then
      update public.profiles set full_name = v_name, updated_at = now() where user_id = v_uid;
      update public.students st set full_name = v_name, updated_at = now() where upper(st.student_code) = m.new_code and st.deleted_at is null;
    end if;
    select photo_path into v_photo from public.cgi_staff_code_photo where code = m.old_code;
    if v_photo is not null and not exists (select 1 from public.cgi_staff_code_photo where code = m.new_code) then
      insert into public.cgi_staff_code_photo (code, photo_path) values (m.new_code, v_photo);
    end if;
    update public.app_settings set value = value - m.old_code where key = 'cgi_staff.codes';
  end loop;
end $$;
