-- Tài liệu giáo viên CGI: sắp theo quyển tài liệu in phát cho học viên (bộ "CGI - Printings" của VGA):
--   1 Bìa · 2 Digital Toolkit · 4 Support Pack · 5 Course Assessment (bản tiếng Việt, kèm bản English).
-- Tất cả file đã khoá tải / in / sao chép với người xem trên Drive. Giữ nguyên các mục khác (trò chơi…).
update public.app_settings
   set value = '[
     {"group": "Quyển tài liệu khoá học", "title": "1 · Bìa khoá học", "kind": "PDF", "lang": "vi",
      "url": "https://drive.google.com/file/d/1A-BSRubA8AS6LLpevhYybpBd_yrnRr4V/view"},
     {"group": "Quyển tài liệu khoá học", "title": "2 · CGI Digital Toolkit", "kind": "PDF", "lang": "vi",
      "url": "https://drive.google.com/file/d/1CV2ww5nPhE4BZaLpOlgj-xjvMtywAt1S/view",
      "en_url": "https://drive.google.com/file/d/1wu7V2V0EpX2eTtZBJ5EhrtEeo-YjrP3i/view"},
     {"group": "Quyển tài liệu khoá học", "title": "4 · CGI Support Pack", "kind": "PDF", "lang": "vi",
      "url": "https://drive.google.com/file/d/1Dy12vsVUEC1dTLgekXv4nivSoVqE1NIf/view",
      "en_url": "https://drive.google.com/file/d/1QxemOBPul8m3y8woxOim7qcOQczg87nT/view"},
     {"group": "Quyển tài liệu khoá học", "title": "5 · CGI Course Assessment", "kind": "PDF", "lang": "vi",
      "url": "https://drive.google.com/file/d/1sm7b5JZSWbN7u34ICefME4OKDMpyx-Vx/view",
      "en_url": "https://drive.google.com/file/d/1xDsFs1EomyXErw0AJ3anR0AdKW_1k3jh/view"}
   ]'::jsonb || coalesce((select jsonb_agg(x order by ord) from jsonb_array_elements(value) with ordinality t(x, ord)
                          where coalesce(x ->> 'kind', '') <> 'PDF'), '[]'::jsonb)
 where key = 'cgi_teacher.files';
