-- Spec 36 · Trang golftre ghép nội dung có sẵn trong trang (do lịch tự động thêm) với nội dung trên Supabase.
-- 1) golftre_public() đánh dấu mục đã sửa qua trang quản trị ("_e": true) và trả thêm "_hidden": các mục đã ẩn,
--    để trang không đưa lại mục đã ẩn. 2) "Xoá" trên trang quản trị nay là ẩn (published = false), không xoá hẳn.
-- Chỉ đổi hàm, không đổi dữ liệu.

create or replace function public.golftre_public()
returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((
    select jsonb_object_agg(kind, items) from (
      select kind, jsonb_agg(case when updated_by is not null then data || '{"_e":true}'::jsonb else data end order by sort, created_at) items
      from public.golftre_items where published group by kind) k), '{}'::jsonb)
  || jsonb_build_object('_hidden', coalesce((
    select jsonb_object_agg(kind, items) from (
      select kind, jsonb_agg(data) items from public.golftre_items where not published group by kind) h), '{}'::jsonb))
$$;

create or replace function public.golftre_delete(p_id uuid)
returns void language plpgsql volatile security definer set search_path = public as $$
declare old public.golftre_items;
begin
  if not public.golftre_can_edit() then raise exception 'forbidden' using errcode = '42501'; end if;
  update public.golftre_items set published = false, updated_at = now(), updated_by = auth.uid()
    where id = p_id returning * into old;
  perform public.golftre_log('golftre.hide', p_id, to_jsonb(old), null);
end $$;
