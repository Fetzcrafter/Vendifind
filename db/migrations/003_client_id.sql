-- ID aus der App, damit doppelt Gesendetes nicht doppelt angelegt wird.
alter table public.machines
  add column client_id text unique check (client_id ~ '^[A-Za-z0-9_-]{1,60}$');
grant select (client_id) on public.machines to anon, authenticated;
grant insert (client_id) on public.machines to authenticated;
