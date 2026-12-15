-- Tài liệu giáo viên CGI: học viên chỉ xem đúng 5 phần của quyển tài liệu in (thư mục "CGI - Printings" của VGA).
-- Bỏ các mục khác (thư mục trò chơi). Giữ nút chuyển English cho các phần đã có bản tiếng Anh.
update public.app_settings
   set value = '[
     {"group": "Quyển tài liệu khoá học", "title": "1 · Bìa khoá học", "kind": "PDF", "lang": "vi",
      "url": "https://drive.google.com/file/d/1A-BSRubA8AS6LLpevhYybpBd_yrnRr4V/view"},
     {"group": "Quyển tài liệu khoá học", "title": "2 · CGI Digital Toolkit", "kind": "PDF", "lang": "vi",
      "url": "https://drive.google.com/file/d/1CV2ww5nPhE4BZaLpOlgj-xjvMtywAt1S/view",
      "en_url": "https://drive.google.com/file/d/1wu7V2V0EpX2eTtZBJ5EhrtEeo-YjrP3i/view"},
     {"group": "Quyển tài liệu khoá học", "title": "3 · CGI Presentation and Tutor Notes", "kind": "PDF", "lang": "vi",
      "url": "https://drive.google.com/file/d/1qZpUf55M55cLL7Ifo755tKE4eT8BNaTX/view"},
     {"group": "Quyển tài liệu khoá học", "title": "4 · CGI Support Pack", "kind": "PDF", "lang": "vi",
      "url": "https://drive.google.com/file/d/1Dy12vsVUEC1dTLgekXv4nivSoVqE1NIf/view",
      "en_url": "https://drive.google.com/file/d/1QxemOBPul8m3y8woxOim7qcOQczg87nT/view"},
     {"group": "Quyển tài liệu khoá học", "title": "5 · CGI Course Assessment", "kind": "PDF", "lang": "vi",
      "url": "https://drive.google.com/file/d/1sm7b5JZSWbN7u34ICefME4OKDMpyx-Vx/view",
      "en_url": "https://drive.google.com/file/d/1xDsFs1EomyXErw0AJ3anR0AdKW_1k3jh/view"}
   ]'::jsonb
 where key = 'cgi_teacher.files';
