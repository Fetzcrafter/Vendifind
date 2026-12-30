-- Nur eigener Server, nach selfhosted_accounts.sql: Anmeldungen (nur Hashes der Tokens).
create table private.sessions (
  token_hash text primary key,
  user_id uuid not null references private.accounts on delete cascade,
  expires_at timestamptz not null
);

create function app.start_session(p_user uuid, p_hash text) returns void
  language sql security definer set search_path = public, private as $$
  delete from private.sessions where expires_at < now();
  insert into private.sessions values (p_hash, p_user, now() + interval '90 days');
$$;
create function app.session_user_id(p_hash text) returns uuid
  language sql stable security definer set search_path = public, private as
  $$ select user_id from private.sessions where token_hash = p_hash and expires_at > now() $$;
create function app.end_session(p_hash text) returns void
  language sql security definer set search_path = public, private as
  $$ delete from private.sessions where token_hash = p_hash $$;

revoke all on function app.start_session(uuid, text), app.session_user_id(text),
  app.end_session(text) from public;
grant execute on function app.start_session(uuid, text), app.session_user_id(text),
  app.end_session(text) to vendifind_server;

-- Konto verwalten. Der Server prüft vorher Anmeldung und aktuelles Passwort.
create function app.password_hash(p_user uuid) returns text
  language sql stable security definer set search_path = public, private as
  $$ select password_hash from private.accounts where user_id = p_user $$;
create function app.set_password(p_user uuid, p_password_hash text) returns void
  language sql security definer set search_path = public, private as $$
  update private.accounts set password_hash = p_password_hash where user_id = p_user;
  delete from private.sessions where user_id = p_user;
$$;
-- Profil, Stimmen, Favoriten und Meldungen hängen per Fremdschlüssel daran.
create function app.delete_account(p_user uuid) returns void
  language sql security definer set search_path = public, private as
  $$ delete from private.accounts where user_id = p_user $$;

revoke all on function app.password_hash(uuid), app.set_password(uuid, text),
  app.delete_account(uuid) from public;
grant execute on function app.password_hash(uuid), app.set_password(uuid, text),
  app.delete_account(uuid) to vendifind_server;
