-- Thành tích giải ngoài (VGA Junior Tour, HNGA, giải quốc tế…) trong hồ sơ học viên.
-- Bảng riêng: KHÔNG ghi vào tournament_results vì bảng đó tính điểm, BXH, SNAG Handicap và điểm thưởng.
-- Admin nhập; phụ huynh, chính học viên và nhân sự được xem học viên thì chỉ đọc.
create table if not exists public.external_results (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default public.default_org_id() references public.organizations(id),
  student_id uuid not null references public.students(id),
  year smallint not null check (year between 1990 and 2100),
  played_on date,                                    -- null: nguồn không nêu ngày
  event_name text not null check (char_length(btrim(event_name)) between 1 and 200),
  division text check (char_length(division) <= 80),
  is_international boolean not null default false,
  rank smallint check (rank > 0),                    -- null: chưa xác nhận được thứ hạng
  award text check (char_length(award) <= 120),      -- danh hiệu ngoài thứ hạng, vd. Cúp VĐV triển vọng
  strokes smallint check (strokes > 0),
  source_name text check (char_length(source_name) <= 120),
  source_url text check (source_url ~ '^https?://'),
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (played_on is null or extract(year from played_on) = year)
);
create unique index if not exists external_results_unique
  on public.external_results (student_id, year, lower(btrim(event_name)), coalesce(lower(btrim(division)), ''));

alter table public.external_results enable row level security;
revoke all on public.external_results from anon;
grant select, insert, update, delete on public.external_results to authenticated;
drop policy if exists external_results_admin on public.external_results;
create policy external_results_admin on public.external_results for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- Đọc theo quyền xem hồ sơ. Hồ sơ đã gộp: đi theo chuỗi gộp nên không phải sửa merge_students / undo_student_merge.
create or replace function public.external_results_list(p_student_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_id uuid := public.league_current_student(p_student_id);
begin
  if auth.uid() is null or not (
    public.is_guardian_of(v_id, false) or public.can_staff_view_student(v_id)
    or exists (select 1 from public.student_accounts a where a.student_id = v_id and a.user_id = auth.uid())
  ) then
    return '[]'::jsonb;
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', r.id, 'year', r.year, 'played_on', r.played_on, 'event_name', r.event_name,
             'division', r.division, 'is_international', r.is_international, 'rank', r.rank, 'award', r.award,
             'strokes', r.strokes, 'source_name', r.source_name, 'source_url', r.source_url)
             order by r.year desc, r.played_on desc nulls last, r.event_name)
    from public.external_results r
    where r.student_id = v_id
       or (r.student_id in (select s.id from public.students s where s.merged_into_student_id is not null)
           and public.league_current_student(r.student_id) = v_id)
  ), '[]'::jsonb);
end $$;

do $$
begin
  revoke execute on function public.external_results_list(uuid) from public, anon;
  grant execute on function public.external_results_list(uuid) to authenticated;
end $$;
