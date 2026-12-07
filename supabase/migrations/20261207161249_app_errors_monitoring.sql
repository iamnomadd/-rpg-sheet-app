create table public.rpg_app_errors (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  user_id uuid,
  session_id text not null check (char_length(session_id) between 1 and 64),
  app_version text not null check (char_length(app_version) between 1 and 40),
  kind text not null check (kind in ('flutter','platform','zone','manual')),
  screen text check (char_length(screen) <= 100),
  message text not null check (char_length(message) between 1 and 2000),
  stack text check (char_length(stack) <= 4000),
  platform text check (char_length(platform) <= 160)
);
create index rpg_app_errors_created_at_idx on public.rpg_app_errors (created_at desc);
alter table public.rpg_app_errors enable row level security;
revoke all on public.rpg_app_errors from anon, authenticated;
grant insert (session_id, app_version, kind, screen, message, stack, platform) on public.rpg_app_errors to anon, authenticated;
create policy "app pode registrar erros" on public.rpg_app_errors for insert to anon, authenticated with check (true);
create or replace function public.rpg_app_errors_before_insert() returns trigger language plpgsql security definer set search_path = '' as $$
begin new.user_id := auth.uid(); new.created_at := now(); return new; end $$;
create trigger rpg_app_errors_before_insert before insert on public.rpg_app_errors for each row execute function public.rpg_app_errors_before_insert();
create or replace function public.rpg_app_errors_cleanup() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  delete from public.rpg_app_errors where created_at < now() - interval '60 days';
  delete from public.rpg_app_errors where id <= (select id from public.rpg_app_errors order by id desc offset 5000 limit 1);
  return null;
end $$;
create trigger rpg_app_errors_cleanup after insert on public.rpg_app_errors for each statement execute function public.rpg_app_errors_cleanup();
revoke execute on function public.rpg_app_errors_before_insert() from public, anon, authenticated;
revoke execute on function public.rpg_app_errors_cleanup() from public, anon, authenticated;
