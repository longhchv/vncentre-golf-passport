-- Lưu từng quả đạt / trượt của mỗi lượt làm thẻ (anh Long, 24/12/2026).
-- shots: mỗi phần của thẻ một phần tử; mảng true/false theo thứ tự đánh, hoặc null nếu phần đó chỉ nhập tổng số.
alter table public.training_challenge_results add column if not exists shots jsonb;

-- Ghi như training_submit_result (giữ nguyên quyền, cách xét đạt, điểm thưởng), kèm từng quả. Số quả đạt phải khớp p_made.
create or replace function public.training_submit_shots(p_student_id uuid, p_challenge_id uuid, p_made int[], p_shots jsonb,
                                                        p_video_url text default null, p_watched boolean default false)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare v_parts jsonb; v_res jsonb; s jsonb; i int;
begin
  select parts into v_parts from public.training_challenges where id = p_challenge_id and is_active;
  if v_parts is null then raise exception 'challenge_not_found' using errcode = '22023'; end if;
  if jsonb_typeof(p_shots) is distinct from 'array' or jsonb_array_length(p_shots) <> jsonb_array_length(v_parts) then
    raise exception 'invalid_made' using errcode = '22023';
  end if;
  for i in 0 .. jsonb_array_length(v_parts) - 1 loop
    s := p_shots -> i;
    continue when jsonb_typeof(s) = 'null';
    if jsonb_typeof(s) <> 'array' then raise exception 'invalid_made' using errcode = '22023'; end if;
    if jsonb_array_length(s) <> (v_parts -> i ->> 'attempts')::int
       or exists (select 1 from jsonb_array_elements(s) x where jsonb_typeof(x) <> 'boolean')
       or (select count(*) from jsonb_array_elements(s) x where x = 'true'::jsonb) is distinct from p_made[i + 1] then
      raise exception 'invalid_made' using errcode = '22023';
    end if;
  end loop;
  v_res := public.training_submit_result(p_student_id, p_challenge_id, p_made, p_video_url, p_watched);
  update public.training_challenge_results set shots = p_shots where id = (v_res ->> 'id')::uuid;
  return v_res;
end $$;
do $$
begin
  revoke execute on function public.training_submit_shots(uuid, uuid, int[], jsonb, text, boolean) from public, anon;
  grant execute on function public.training_submit_shots(uuid, uuid, int[], jsonb, text, boolean) to authenticated;
end $$;
