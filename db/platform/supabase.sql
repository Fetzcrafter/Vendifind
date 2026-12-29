-- Nur für Supabase: vor den Migrationen ausführen.
create extension if not exists citext;
create schema if not exists app;
create schema if not exists private;
grant usage on schema app to anon, authenticated, service_role;

create function app.user_id() returns uuid language sql stable as
  $$ select auth.uid() $$;
