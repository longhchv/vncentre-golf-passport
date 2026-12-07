-- coach.vncentre.net: bài HLV gửi khi hồ sơ CHƯA được duyệt nhận (mẹo, bài học, lớp/sự kiện)
-- đi lên với coach_slug = null nên hiện trên trang nhưng không gắn tên HLV, không hiện ở hồ sơ.
-- Sửa: khi VN Centre duyệt nhận hồ sơ, tự gắn các bài chưa ghi tên hồ sơ của chính tài khoản đó
-- vào hồ sơ vừa duyệt (chỉ khi tài khoản có đúng một hồ sơ đã duyệt). Kèm sửa dữ liệu cũ.

create or replace function public.coach_site_link_orphans(p_user uuid)
returns int language plpgsql volatile security definer set search_path = public as $$
declare v_slug text; v_n int := 0;
begin
  if (select count(*) from public.coach_site_claims where user_id = p_user and status = 'approved') <> 1 then
    return 0;
  end if;
  select coach_slug into v_slug from public.coach_site_claims where user_id = p_user and status = 'approved';
  update public.coach_site_posts
     set coach_slug = v_slug, updated_at = now()
   where user_id = p_user and coach_slug is null and kind in ('tip', 'lesson', 'event');
  get diagnostics v_n = row_count;
  if v_n > 0 then
    insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
    values (auth.uid(), 'coach_site.link_posts', 'coach_site_claim', null,
            jsonb_build_object('user_id', p_user, 'coach_slug', v_slug, 'posts', v_n));
  end if;
  return v_n;
end $$;
revoke execute on function public.coach_site_link_orphans(uuid) from public, anon, authenticated;

create or replace function public.coach_site_review_claim(p_id uuid, p_approve boolean, p_note text default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare c public.coach_site_claims; v_linked int := 0;
begin
  if not public.is_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into c from public.coach_site_claims where id = p_id for update;
  if c.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  if p_approve and c.status <> 'pending' then raise exception 'not_pending' using errcode = '22023'; end if;
  if not p_approve and c.status not in ('pending', 'approved') then raise exception 'not_pending' using errcode = '22023'; end if;
  if p_approve and exists (select 1 from public.coach_site_claims where coach_slug = c.coach_slug and status = 'approved') then
    raise exception 'already_claimed' using errcode = '23505';
  end if;
  update public.coach_site_claims
     set status = case when p_approve then 'approved' when c.status = 'approved' then 'revoked' else 'rejected' end,
         reviewed_by = auth.uid(), reviewed_at = now(), review_note = nullif(btrim(coalesce(p_note, '')), '')
   where id = p_id returning * into c;
  if p_approve then v_linked := public.coach_site_link_orphans(c.user_id); end if;
  insert into public.audit_logs (actor_user_id, action, entity_type, entity_id, after)
  values (auth.uid(), 'coach_site.review_claim', 'coach_site_claim', p_id,
          jsonb_build_object('status', c.status, 'coach_slug', c.coach_slug, 'note', c.review_note, 'linked_posts', v_linked));
  return jsonb_build_object('id', p_id, 'status', c.status, 'linked_posts', v_linked);
end $$;

-- Sửa dữ liệu cũ: các tài khoản đã được duyệt nhận hồ sơ
do $$ declare u uuid; begin
  for u in select distinct user_id from public.coach_site_claims where status = 'approved' loop
    perform public.coach_site_link_orphans(u);
  end loop;
end $$;
