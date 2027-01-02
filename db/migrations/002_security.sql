-- Rechte: ohne Konto nur lesen, mit Konto nur Eigenes schreiben.

-- Prüffunktionen laufen als Eigentümer, damit Regeln sich nicht gegenseitig blockieren.
create function app.is_admin() returns boolean
  language sql stable security definer set search_path = '' as
  $$ select exists (select from public.profiles where id = app.user_id() and is_admin) $$;
create function app.is_member(op uuid) returns boolean
  language sql stable security definer set search_path = '' as
  $$ select exists (select from public.operator_members where operator_id = op and user_id = app.user_id()) $$;
create function app.operates(machine uuid) returns boolean
  language sql stable security definer set search_path = '' as
  $$ select exists (select from public.machines m
       join public.operator_members om on om.operator_id = m.operator_id
       where m.id = machine and om.user_id = app.user_id()) $$;

create function app.touch() returns trigger language plpgsql as
  $$ begin new.updated_at := now(); return new; end $$;
create trigger machines_touch before update on public.machines
  for each row execute function app.touch();

-- Supabase vergibt auf neue Tabellen von sich aus alle Rechte. Deshalb erst alles entziehen.
revoke all on public.categories, public.category_labels, public.profiles, public.operators,
  public.operator_members, public.machines, public.statements, public.votes, public.favorites,
  public.machine_reports, public.photos, public.photo_reports from public, anon, authenticated;
grant all on public.categories, public.category_labels, public.profiles, public.operators,
  public.operator_members, public.machines, public.statements, public.votes, public.favorites,
  public.machine_reports, public.photos, public.photo_reports to service_role;

alter table public.categories enable row level security;
alter table public.category_labels enable row level security;
alter table public.profiles enable row level security;
alter table public.operators enable row level security;
alter table public.operator_members enable row level security;
alter table public.machines enable row level security;
alter table public.statements enable row level security;
alter table public.votes enable row level security;
alter table public.favorites enable row level security;
alter table public.machine_reports enable row level security;
alter table public.photos enable row level security;
alter table public.photo_reports enable row level security;

-- Stammdaten
grant select on public.categories, public.category_labels, public.operators to anon, authenticated;
create policy read_all on public.categories for select using (true);
create policy read_all on public.category_labels for select using (true);
create policy read_all on public.operators for select using (true);

grant select on public.operator_members to authenticated;
create policy read_own on public.operator_members for select using (user_id = app.user_id());

-- Profil: nur das eigene, nur der Anzeigename ist änderbar.
grant select, update (display_name) on public.profiles to authenticated;
create policy read_own on public.profiles for select using (id = app.user_id());
create policy update_own on public.profiles for update using (id = app.user_id());

-- Automaten. created_by ist bewusst nicht lesbar (Datenschutz).
grant select (id, name, category, location, country_code, origin, operator_id, osm_type, osm_id,
  status, created_at, updated_at) on public.machines to anon, authenticated;
grant insert (id, name, category, location, country_code, origin, operator_id, created_by)
  on public.machines to authenticated;
grant update (name, category, location, status) on public.machines to authenticated;
create policy read_active on public.machines for select
  using (status = 'active' or app.is_admin() or app.operates(id));
create policy insert_own on public.machines for insert with check (
  created_by = app.user_id() and (
    (origin = 'user' and operator_id is null) or
    (origin = 'operator' and app.is_member(operator_id))));
-- 'removed' ist die Admin-Sperre: Betreiber können sie weder setzen noch aufheben.
create policy update_operator on public.machines for update
  using (app.is_admin() or (app.operates(id) and status <> 'removed'))
  with check (app.is_admin() or (app.operates(id) and status <> 'removed'));

-- Angaben
grant select (id, machine_id, kind, origin, product_name, price_minor, currency, value, lang,
  created_at, hidden_at) on public.statements to anon, authenticated;
grant insert (id, machine_id, kind, origin, product_name, price_minor, currency, value, lang,
  created_by) on public.statements to authenticated;
grant update (hidden_at) on public.statements to authenticated;
create policy read_visible on public.statements for select using (
  app.is_admin() or app.operates(machine_id) or
  (hidden_at is null and exists (select from public.machines m
     where m.id = machine_id and m.status = 'active')));
create policy insert_own on public.statements for insert with check (
  created_by = app.user_id()
  and exists (select from public.machines m where m.id = machine_id and m.status = 'active')
  and (origin = 'user' or (origin = 'operator' and app.operates(machine_id))));
-- Ausblenden statt löschen: Moderation und Betreiber eigene Betreiber-Angaben.
create policy hide on public.statements for update
  using (app.is_admin() or (origin = 'operator' and hidden_at is null and app.operates(machine_id)))
  with check (app.is_admin() or (origin = 'operator' and hidden_at is not null));

-- Stimmen: jeder sieht nur seine; Summen gibt es über die Sicht statement_scores.
grant select, delete, insert, update (value) on public.votes to authenticated;
create policy own on public.votes for all using (user_id = app.user_id())
  with check (user_id = app.user_id()
    and exists (select from public.statements s where s.id = statement_id and s.hidden_at is null));

grant select, insert, delete on public.favorites to authenticated;
create policy own on public.favorites for all
  using (user_id = app.user_id()) with check (user_id = app.user_id());

grant select on public.machine_reports to authenticated;
grant insert (machine_id, user_id, kind, note) on public.machine_reports to authenticated;
grant update (resolved_at) on public.machine_reports to authenticated;
create policy read_own on public.machine_reports for select
  using (user_id = app.user_id() or app.is_admin() or app.operates(machine_id));
create policy insert_own on public.machine_reports for insert with check (user_id = app.user_id());
create policy resolve on public.machine_reports for update
  using (app.is_admin() or app.operates(machine_id));

grant select (id, machine_id, path, status, created_at) on public.photos to anon, authenticated;
grant insert (id, machine_id, uploaded_by, path) on public.photos to authenticated;
grant update (status) on public.photos to authenticated;
create policy read_visible on public.photos for select using (status = 'visible' or app.is_admin());
create policy insert_own on public.photos for insert with check (uploaded_by = app.user_id());
create policy moderate on public.photos for update using (app.is_admin());

grant select, insert on public.photo_reports to authenticated;
create policy read_own on public.photo_reports for select
  using (user_id = app.user_id() or app.is_admin());
create policy insert_own on public.photo_reports for insert with check (user_id = app.user_id());

-- Öffentliche Summen ohne Namen. Diese Sichten laufen absichtlich mit Eigentümerrechten
-- und filtern deshalb selbst auf Sichtbares.
create view public.statement_scores as
  select s.id as statement_id,
         count(*) filter (where v.value = 1) as up,
         count(*) filter (where v.value = -1) as down
  from public.statements s
  join public.machines m on m.id = s.machine_id and m.status = 'active'
  left join public.votes v on v.statement_id = s.id
  where s.hidden_at is null
  group by s.id;

create view public.machine_report_counts as
  select r.machine_id, r.kind, count(*) as reports, max(r.created_at) as last_reported_at
  from public.machine_reports r
  join public.machines m on m.id = r.machine_id and m.status = 'active'
  where r.resolved_at is null
  group by r.machine_id, r.kind;

revoke all on public.statement_scores, public.machine_report_counts from public, anon, authenticated;
grant select on public.statement_scores, public.machine_report_counts
  to anon, authenticated, service_role;

-- Kartenausschnitt laden (höchstens 1000 auf einmal).
create function public.machines_in_bbox(south float8, west float8, north float8, east float8,
    max_rows int default 500)
  returns table (id uuid, name text, category text, lat float8, lon float8,
    origin public.origin, verified boolean)
  language sql stable as
$$
  select m.id, m.name, m.category, st_y(m.location::geometry), st_x(m.location::geometry),
         m.origin, m.operator_id is not null
  from public.machines m
  where m.status = 'active'
    and m.location::geometry && st_makeenvelope(west, south, east, north, 4326)
  order by m.id
  limit least(greatest(max_rows, 0), 1000)
$$;
create index machines_geom_idx on public.machines using gist ((location::geometry));
