-- Spec 38: bỏ nhóm "Giáo trình Golf học đường" khỏi tài liệu hỗ trợ giáo viên trên cgi.vncentre.net (theo yêu cầu 15/12/2026).
update public.app_settings
   set value = coalesce((select jsonb_agg(x) from jsonb_array_elements(value) x
                         where x ->> 'group' is distinct from 'Giáo trình Golf học đường'), '[]'::jsonb)
 where key = 'cgi_teacher.files';
