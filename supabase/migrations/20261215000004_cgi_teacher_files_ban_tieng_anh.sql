-- Tài liệu giáo viên CGI: thêm bản tiếng Anh cho Support Pack và Digital Toolkit (bản đang có là tiếng Việt).
-- Trang cgi.vncentre.net/giao-vien/ dùng en_url / en_dl để xem trực tiếp trên trang, chuyển Tiếng Việt / English.
update public.app_settings
   set value = coalesce((
     select jsonb_agg(
              case
                when x ->> 'title' like 'CGI Support Pack%' then x || jsonb_build_object(
                  'lang', 'vi',
                  'en_url', 'https://drive.google.com/file/d/1QxemOBPul8m3y8woxOim7qcOQczg87nT/view',
                  'en_dl', 'https://drive.google.com/uc?export=download&id=1QxemOBPul8m3y8woxOim7qcOQczg87nT')
                when x ->> 'title' like 'CGI Digital Toolkit%' then x || jsonb_build_object(
                  'lang', 'vi',
                  'en_url', 'https://drive.google.com/file/d/1wu7V2V0EpX2eTtZBJ5EhrtEeo-YjrP3i/view',
                  'en_dl', 'https://drive.google.com/uc?export=download&id=1wu7V2V0EpX2eTtZBJ5EhrtEeo-YjrP3i')
                else x end
              order by ord)
       from jsonb_array_elements(value) with ordinality t(x, ord)), '[]'::jsonb)
 where key = 'cgi_teacher.files';
