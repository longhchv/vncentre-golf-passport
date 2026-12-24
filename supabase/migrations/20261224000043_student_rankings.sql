-- Thứ hạng hiện tại ở màn hình đầu (24/12/2026): VGA Junior, WAGR (admin nhập theo nguồn) và SNAG Golf League (tự tính).
create table if not exists public.external_rankings (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default public.default_org_id() references public.organizations(id),
  student_id uuid not null references public.students(id),
  source text not null check (source in ('vga', 'wagr')),
  division text check (char_length(division) <= 60),       -- vd. U11 Nam; WAGR để trống
  rank int not null check (rank > 0),
  as_of date not null default public.vn_today(),
  source_url text check (source_url ~ '^https?://'),
  updated_by uuid default auth.uid(),
  updated_at timestamptz not null default now(),
  unique (student_id, source)
);
alter table public.external_rankings enable row level security;
revoke all on public.external_rankings from anon;
grant select, insert, update, delete on public.external_rankings to authenticated;
drop policy if exists external_rankings_admin on public.external_rankings;
create policy external_rankings_admin on public.external_rankings for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

create or replace function public.student_rankings(p_student_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_id uuid := public.league_current_student(p_student_id); v_l jsonb; v_out jsonb;
begin
  if auth.uid() is null or not (
    public.is_guardian_of(v_id, false) or public.can_staff_view_student(v_id)
    or exists (select 1 from public.student_accounts a where a.student_id = v_id and a.user_id = auth.uid())
  ) then
    return '[]'::jsonb;
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('source', x.source, 'division', x.division, 'rank', x.rank, 'as_of', x.as_of,
           'source_url', x.source_url) order by x.source), '[]'::jsonb) into v_out
  from (select distinct on (r.source) r.* from public.external_rankings r
        where r.student_id = v_id
           or (r.student_id in (select s.id from public.students s where s.merged_into_student_id is not null)
               and public.league_current_student(r.student_id) = v_id)
        order by r.source, r.as_of desc) x;
  v_l := public.league_student_summary(v_id);
  if v_l ->> 'rank' is not null then
    v_out := v_out || jsonb_build_array(jsonb_build_object('source', 'snag', 'rank', (v_l ->> 'rank')::int,
      'tied', coalesce((v_l ->> 'tied')::boolean, false), 'players', (v_l ->> 'players')::int));
  end if;
  return v_out;
end $$;
do $$
begin
  revoke execute on function public.student_rankings(uuid) from public, anon;
  grant execute on function public.student_rankings(uuid) to authenticated;
end $$;

-- VNC-077737: hạng 18 bảng U11 Nam trên vgajunior.com (xem ngày 24/12/2026)
insert into public.external_rankings (student_id, source, division, rank, as_of, source_url)
select public.vnc_student_id('077737'), 'vga', 'U11 Nam', 18, date '2026-12-24', 'https://vgajunior.com/#/ranking'
where public.vnc_student_id('077737') is not null
on conflict (student_id, source) do nothing;
