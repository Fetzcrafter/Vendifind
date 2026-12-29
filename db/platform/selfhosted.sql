-- Nur für den eigenen Server: liefert, was Supabase sonst selbst mitbringt.
-- Vor den Migrationen ausführen, als Datenbank-Administrator.

do $$ begin
  if not exists (select from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
  if not exists (select from pg_roles where rolname = 'service_role') then create role service_role nologin bypassrls; end if;
  -- Mit dieser Rolle meldet sich der Server an. Passwort erst auf dem Server setzen, nie ins Repo.
  if not exists (select from pg_roles where rolname = 'vendifind_server') then create role vendifind_server login noinherit; end if;
end $$;
grant anon, authenticated to vendifind_server;

create extension if not exists citext;
create schema if not exists app;
create schema if not exists private;
grant usage on schema app to anon, authenticated, service_role, vendifind_server;

create table private.accounts (
  user_id uuid primary key default gen_random_uuid(),
  email citext not null unique check (email like '%_@_%'),
  password_hash text not null,  -- der Server hasht (z. B. Argon2id), nie Klartext
  created_at timestamptz not null default now()
);

-- Der Server setzt nach geprüfter Anmeldung je Transaktion:
--   set local role authenticated;  set local app.user_id = '<uuid>';
create function app.user_id() returns uuid language sql stable as
  $$ select nullif(current_setting('app.user_id', true), '')::uuid $$;
