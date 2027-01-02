-- Nur eigener Server, nach selfhosted_sessions.sql: was die SQLite-Ablage auch kann
-- (Preise, Stimmen, Fotos, Betreiber, Verwaltung, Dev-Rechte). Automaten werden über ihre
-- Text-ID angesprochen, damit es auch für Einträge aus OpenStreetMap geht.
-- Nur der Server kommt an diese Tabellen, nicht anon oder authenticated.

create schema srv;
grant usage on schema srv to vendifind_server;

alter table private.accounts add column nr bigint generated always as identity unique;
alter table public.machines add column nr bigint generated always as identity unique;
alter table public.machine_reports add column nr bigint generated always as identity unique;

create table srv.products (
  id bigint generated always as identity primary key,
  machine_id text not null,
  name text not null,
  cents integer not null,
  created_by uuid references private.accounts on delete set null
);
create index on srv.products (machine_id);
create table srv.votes (
  product_id bigint not null references srv.products on delete cascade,
  voter uuid not null references private.accounts on delete cascade,
  value integer not null check (value in (-1, 1)),
  primary key (product_id, voter)
);
create table srv.confirmations (
  machine_id text not null,
  voter uuid not null references private.accounts on delete cascade,
  at bigint not null,
  primary key (machine_id, voter)
);
create table srv.status (
  machine_id text not null,
  voter uuid not null references private.accounts on delete cascade,
  kind text not null check (kind in ('empty', 'broken')),
  at bigint not null,
  primary key (machine_id, voter)
);
create table srv.favorites (
  voter uuid not null references private.accounts on delete cascade,
  machine_id text not null,
  primary key (voter, machine_id)
);
create table srv.photos (
  id bigint generated always as identity primary key,
  machine_id text not null,
  created_by uuid not null references private.accounts on delete cascade,
  data bytea not null
);
create index on srv.photos (machine_id);
create table srv.photo_reports (
  photo_id bigint not null references srv.photos on delete cascade,
  voter uuid not null references private.accounts on delete cascade,
  primary key (photo_id, voter)
);
create table srv.photo_votes (
  photo_id bigint not null references srv.photos on delete cascade,
  voter uuid not null references private.accounts on delete cascade,
  value integer not null check (value in (-1, 1)),
  primary key (photo_id, voter)
);
create table srv.claims (
  id bigint generated always as identity primary key,
  machine_id text not null,
  user_id uuid not null references private.accounts on delete cascade,
  name text not null,
  note text not null,
  status text not null check (status in ('pending', 'approved')),
  at bigint not null,
  unique (machine_id, user_id)
);
create table srv.dev_devices (
  id bigint generated always as identity primary key,
  user_id uuid not null references private.accounts on delete cascade,
  device text not null,
  name text not null,
  rights text not null default '',
  expires_at bigint,
  token_hash text,
  requested_at bigint not null,
  unique (user_id, device)
);
create table srv.blocked (user_id uuid primary key references private.accounts on delete cascade);
create table srv.audit (
  id bigint generated always as identity primary key,
  at bigint not null,
  text text not null
);

grant select, insert, update, delete on all tables in schema srv to vendifind_server;

-- Ausschnitte fremder Tabellen. Die Sichten laufen mit den Rechten des Eigentümers.
create view srv.accounts as select user_id, nr, email::text as email from private.accounts;
create view srv.machines as
  select nr, coalesce(client_id, id::text) as machine_id, name, category,
    st_y(location::geometry) as lat, st_x(location::geometry) as lon, created_at
  from public.machines where status = 'active';
create view srv.reports as
  select r.nr, m.name, r.note, r.created_at
  from public.machine_reports r join public.machines m on m.id = r.machine_id
  where r.resolved_at is null;
grant select on srv.accounts, srv.machines, srv.reports to vendifind_server;

create function srv.resolve_report(p_nr bigint) returns boolean
  language plpgsql security definer set search_path = public as $$
begin
  update public.machine_reports set resolved_at = now() where nr = p_nr and resolved_at is null;
  return found;
end $$;

-- Samt allem, was an der ID hängt.
create function srv.delete_machine(p_nr bigint) returns boolean
  language plpgsql security definer set search_path = public, srv as $$
declare key text;
begin
  delete from public.machines where nr = p_nr returning coalesce(client_id, id::text) into key;
  if key is null then return false; end if;
  delete from srv.products where machine_id = key;
  delete from srv.photos where machine_id = key;
  delete from srv.confirmations where machine_id = key;
  delete from srv.status where machine_id = key;
  delete from srv.favorites where machine_id = key;
  delete from srv.claims where machine_id = key;
  return true;
end $$;

revoke all on function srv.resolve_report(bigint), srv.delete_machine(bigint) from public;
grant execute on function srv.resolve_report(bigint), srv.delete_machine(bigint)
  to vendifind_server;

-- Beim Sperren eines Kontos.
create function app.end_sessions(p_user uuid) returns void
  language sql security definer set search_path = public, private as
  $$ delete from private.sessions where user_id = p_user $$;
revoke all on function app.end_sessions(uuid) from public;
grant execute on function app.end_sessions(uuid) to vendifind_server;
