-- Nur eigener Server, nach den Migrationen: Registrierung und Anmeldung.
alter table public.profiles
  add constraint profiles_account_fk foreign key (id) references private.accounts on delete cascade;

create function app.register(p_email text, p_password_hash text) returns uuid
  language plpgsql security definer set search_path = public, private as $$
declare new_id uuid;
begin
  insert into private.accounts (email, password_hash)
    values (p_email, p_password_hash) returning user_id into new_id;
  insert into public.profiles (id) values (new_id);
  return new_id;
end $$;

create function app.credentials(p_email text) returns table (user_id uuid, password_hash text)
  language sql stable security definer set search_path = public, private as
  $$ select user_id, password_hash from private.accounts where email = p_email::citext $$;

revoke all on function app.register(text, text), app.credentials(text) from public;
grant execute on function app.register(text, text), app.credentials(text) to vendifind_server;
