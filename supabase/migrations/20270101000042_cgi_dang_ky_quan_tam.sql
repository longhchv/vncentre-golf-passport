-- Đăng ký quan tâm khoá CGI tiếp theo (trang chủ cgi.vncentre.net): ai cũng gửi được, ban tổ chức xem danh sách.
create table if not exists public.cgi_interest (
  id         uuid primary key default gen_random_uuid(),
  course     text not null default 'next',
  full_name  text not null check (char_length(full_name) between 2 and 100),
  phone      text not null check (char_length(phone) between 9 and 20),
  email      text check (email is null or char_length(email) <= 120),
  org        text not null default '' check (char_length(org) <= 200),
  province   text not null default '' check (char_length(province) <= 80),
  role       text not null default '' check (char_length(role) <= 40),
  note       text not null default '' check (char_length(note) <= 1000),
  status     text not null default 'new' check (status in ('new', 'contacted', 'registered', 'closed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index if not exists cgi_interest_phone on public.cgi_interest (course, phone);
create index if not exists cgi_interest_created on public.cgi_interest (created_at desc);
alter table public.cgi_interest enable row level security;
revoke all on public.cgi_interest from anon, authenticated;

create or replace function public.cgi_interest_submit(p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
  v_name text := left(btrim(coalesce(p ->> 'full_name', '')), 100);
  v_phone text := regexp_replace(coalesce(p ->> 'phone', ''), '[^0-9+]', '', 'g');
  v_email text := nullif(lower(left(btrim(coalesce(p ->> 'email', '')), 120)), '');
  v_recent int;
begin
  if jsonb_typeof(p) <> 'object' or pg_column_size(p) > 4000 then raise exception 'payload_invalid' using errcode = '22023'; end if;
  if char_length(v_name) < 2 then raise exception 'name_required' using errcode = '22023'; end if;
  if v_phone !~ '^\+?[0-9]{9,15}$' then raise exception 'phone_invalid' using errcode = '22023'; end if;
  if v_email is not null and v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'email_invalid' using errcode = '22023'; end if;
  -- Chặn gửi dồn dập: tối đa 60 lượt mới trong 10 phút cho cả trang
  select count(*) into v_recent from public.cgi_interest where created_at > now() - interval '10 minutes';
  if v_recent >= 60 then raise exception 'rate_limited' using errcode = '54000'; end if;
  insert into public.cgi_interest (full_name, phone, email, org, province, role, note)
  values (v_name, v_phone, v_email, left(btrim(coalesce(p ->> 'org', '')), 200), left(btrim(coalesce(p ->> 'province', '')), 80),
          left(btrim(coalesce(p ->> 'role', '')), 40), left(btrim(coalesce(p ->> 'note', '')), 1000))
  on conflict (course, phone) do update set full_name = excluded.full_name, email = coalesce(excluded.email, cgi_interest.email),
     org = excluded.org, province = excluded.province, role = excluded.role, note = excluded.note, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.cgi_interest_submit(jsonb) from public;
grant execute on function public.cgi_interest_submit(jsonb) to anon, authenticated;

create or replace function public.cgi_interest_list()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'full_name', full_name, 'phone', phone, 'email', email, 'org', org,
           'province', province, 'role', role, 'note', note, 'status', status, 'created_at', created_at, 'updated_at', updated_at)
           order by created_at desc) from public.cgi_interest where course = 'next'), '[]'::jsonb);
end $$;
revoke all on function public.cgi_interest_list() from public, anon;
grant execute on function public.cgi_interest_list() to authenticated;

create or replace function public.cgi_interest_set(p_id uuid, p_status text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_status not in ('new', 'contacted', 'registered', 'closed') then raise exception 'invalid_value: status' using errcode = '22023'; end if;
  update public.cgi_interest set status = p_status, updated_at = now() where id = p_id;
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.cgi_interest_set(uuid, text) from public, anon;
grant execute on function public.cgi_interest_set(uuid, text) to authenticated;
