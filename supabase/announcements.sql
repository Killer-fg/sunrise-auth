-- Execute apos setup.sql. Nao altera tabelas de licencas existentes.
begin;
create table public.sunrise_announcements (
 id uuid primary key default gen_random_uuid(),
 title text not null check(length(title) between 3 and 120),
 body text not null check(length(body) between 10 and 4000),
 published boolean not null default false,
 author_id uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now()
);
create index sunrise_announcements_feed on public.sunrise_announcements(created_at desc) where published;
alter table public.sunrise_announcements enable row level security;
revoke all on public.sunrise_announcements from anon,authenticated;
grant all on public.sunrise_announcements to service_role;
commit;
