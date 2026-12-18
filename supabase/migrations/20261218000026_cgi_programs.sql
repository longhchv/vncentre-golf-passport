-- Chương trình sắp tới (tập huấn, khoá chuyên đề, hoạt động) cho học viên CGI. Ban tổ chức thêm/sửa/ẩn, học viên đã đăng nhập xem.
create table if not exists public.cgi_programs (
  id         uuid primary key default gen_random_uuid(),
  title      text not null check (char_length(btrim(title)) between 2 and 150),
  when_text  text not null default '' check (char_length(when_text) <= 120),
  place      text not null default '' check (char_length(place) <= 200),
  body       text not null default '' check (char_length(body) <= 2000),
  url        text check (url is null or (url ~ '^https://\S+$' and char_length(url) <= 600)),
  active     boolean not null default true,
  sort_date  date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.cgi_programs enable row level security;

create or replace function public.cgi_programs_list()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'forbidden' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(p) order by p.sort_date nulls last, p.created_at desc)
    from public.cgi_programs p where p.active or public.cgi_is_staff()), '[]'::jsonb);
end $$;

create or replace function public.cgi_program_save(p jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare r public.cgi_programs; v_id uuid := nullif(p ->> 'id', '')::uuid;
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  if v_id is null then
    insert into public.cgi_programs (title, when_text, place, body, url, sort_date, active)
    values (btrim(p ->> 'title'), coalesce(p ->> 'when_text', ''), coalesce(p ->> 'place', ''), coalesce(p ->> 'body', ''),
            nullif(btrim(coalesce(p ->> 'url', '')), ''), nullif(p ->> 'sort_date', '')::date, coalesce((p ->> 'active')::boolean, true))
    returning * into r;
  else
    update public.cgi_programs set
      title = coalesce(btrim(p ->> 'title'), title), when_text = coalesce(p ->> 'when_text', when_text),
      place = coalesce(p ->> 'place', place), body = coalesce(p ->> 'body', body),
      url = case when p ? 'url' then nullif(btrim(coalesce(p ->> 'url', '')), '') else url end,
      sort_date = case when p ? 'sort_date' then nullif(p ->> 'sort_date', '')::date else sort_date end,
      active = coalesce((p ->> 'active')::boolean, active), updated_at = now()
     where id = v_id returning * into r;
    if r.id is null then raise exception 'not_found' using errcode = 'P0002'; end if;
  end if;
  return to_jsonb(r);
end $$;

create or replace function public.cgi_program_delete(p_id uuid)
returns boolean language plpgsql volatile security definer set search_path = public as $$
begin
  if not public.cgi_is_staff() then raise exception 'forbidden' using errcode = '42501'; end if;
  delete from public.cgi_programs where id = p_id;
  return found;
end $$;

do $$ declare f text; begin
  foreach f in array array['public.cgi_programs_list()', 'public.cgi_program_save(jsonb)', 'public.cgi_program_delete(uuid)'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
