\set ON_ERROR_STOP 1
-- Erwartet, dass eine Anweisung scheitert.
create function public.fails(q text) returns void language plpgsql as $$
begin
  begin
    execute q;
  exception when insufficient_privilege or check_violation or unique_violation then return;
  end;
  raise exception 'hätte scheitern müssen: %', q;
end $$;
-- Wie viele Zeilen ändert eine Anweisung?
create function public.changed(q text) returns bigint language plpgsql as $$
declare n bigint;
begin execute q; get diagnostics n = row_count; return n; end $$;

set role vendifind_server;
select app.register('a@example.org', 'hash-a') as a \gset
select app.register('b@example.org', 'hash-b') as b \gset
select app.register('op@example.org', 'hash-o') as o \gset
select app.register('admin@example.org', 'hash-x') as x \gset
select public.fails($$ select app.register('A@example.org', 'h') $$);
select public.fails($$ select * from private.accounts $$);
reset role;

update public.profiles set is_admin = true where id = :'x';
insert into public.operators (id, name) values ('10000000-0000-0000-0000-000000000000', 'Testbetreiber');
insert into public.operator_members values ('10000000-0000-0000-0000-000000000000', :'o');

-- Konto A legt Automat und Preis an.
set role authenticated;
set app.user_id = :'a';
insert into public.machines (id, name, category, location, created_by)
  values ('20000000-0000-0000-0000-000000000001', 'Testautomat', 'drinks', 'point(9.99 53.55)', :'a');
insert into public.statements (id, machine_id, kind, product_name, price_minor, currency, created_by)
  values ('30000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001',
          'price', 'Wasser', 150, 'EUR', :'a');
select public.fails(format($$ insert into public.machines (name, category, location, created_by)
  values ('x', 'drinks', 'point(0 0)', %L) $$, :'b'));                       -- fremdes Konto
select public.fails(format($$ insert into public.machines (name, category, location, created_by, origin)
  values ('x', 'drinks', 'point(0 0)', %L, 'osm') $$, :'a'));                -- OSM nur per Import
select public.fails(format($$ insert into public.statements (machine_id, kind, value, origin, created_by)
  values ('20000000-0000-0000-0000-000000000001', 'opening_hours', '24/7', 'operator', %L) $$, :'a'));
select public.fails($$ update public.profiles set is_admin = true $$);
do $$ begin
  assert public.changed($q$ update public.machines set name = 'gekapert' $q$) = 0, 'kein Betreiber';
end $$;

-- Konto B stimmt ab: genau eine Stimme.
set app.user_id = :'b';
insert into public.votes values ('30000000-0000-0000-0000-000000000001', :'b', 1);
select public.fails(format($$ insert into public.votes values
  ('30000000-0000-0000-0000-000000000001', %L, -1) $$, :'b'));
select public.fails(format($$ insert into public.votes values
  ('30000000-0000-0000-0000-000000000001', %L, 1) $$, :'a'));
insert into public.machine_reports (machine_id, user_id, kind)
  values ('20000000-0000-0000-0000-000000000001', :'b', 'empty');
insert into public.favorites values (:'b', '20000000-0000-0000-0000-000000000001');
insert into public.photos (id, machine_id, uploaded_by, path)
  values ('40000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', :'b', 'a.jpg');
select public.fails(format($$ insert into public.photos (machine_id, uploaded_by, path, status)
  values ('20000000-0000-0000-0000-000000000001', %L, 'b.jpg', 'visible') $$, :'b'));

set app.user_id = :'a';
do $$ begin
  assert (select count(*) from public.votes) = 0, 'fremde Stimmen unsichtbar';
  assert (select count(*) from public.favorites) = 0, 'fremde Favoriten unsichtbar';
  assert (select count(*) from public.machine_reports) = 0, 'fremde Meldungen unsichtbar';
  assert (select count(*) from public.profiles) = 1, 'nur eigenes Profil';
end $$;

-- Ohne Konto: lesen ja, schreiben nein.
set role anon;
reset app.user_id;
do $$ begin
  assert (select count(*) from public.machines_in_bbox(53, 9, 54, 11)) = 1, 'Ausschnitt findet Automat';
  assert (select count(*) from public.machines_in_bbox(48, 9, 49, 11)) = 0, 'anderer Ausschnitt leer';
  assert (select up from public.statement_scores) = 1, 'Stimme gezählt';
  assert (select reports from public.machine_report_counts) = 1, 'Meldung gezählt';
  assert (select count(*) from public.photos) = 0, 'ungeprüftes Foto unsichtbar';
  assert (select count(*) from public.category_labels where lang = 'de') = 9;
end $$;
select public.fails($$ insert into public.machines (name, category, location) values ('x','drinks','point(0 0)') $$);
select public.fails($$ select created_by from public.machines $$);
select public.fails($$ select * from public.votes $$);
select public.fails($$ select * from public.profiles $$);

-- Admin gibt Foto frei.
set role authenticated;
set app.user_id = :'x';
update public.photos set status = 'visible';
set role anon;
reset app.user_id;
do $$ begin assert (select count(*) from public.photos) = 1, 'freigegeben'; end $$;

-- Betreiber pflegt nur seinen Automaten.
reset role;
update public.machines set operator_id = '10000000-0000-0000-0000-000000000000';
set role authenticated;
set app.user_id = :'o';
do $$ begin
  assert public.changed($q$ update public.machines set name = 'Vom Betreiber' $q$) = 1;
end $$;
insert into public.statements (machine_id, kind, value, origin, created_by)
  values ('20000000-0000-0000-0000-000000000001', 'opening_hours', '24/7', 'operator', :'o');
-- Ausblenden entfernt den Automaten aus allen öffentlichen Ansichten.
update public.machines set status = 'hidden';
set role anon;
reset app.user_id;
do $$ begin
  assert (select count(*) from public.machines) = 0;
  assert (select count(*) from public.statements) = 0;
  assert (select count(*) from public.statement_scores) = 0;
  assert (select count(*) from public.machine_report_counts) = 0;
end $$;

-- Admin-Sperre kann der Betreiber nicht aufheben.
reset role;
update public.machines set status = 'removed';
set role authenticated;
set app.user_id = :'o';
do $$ begin
  assert public.changed($q$ update public.machines set status = 'active' $q$) = 0, 'Sperre bleibt';
end $$;

-- Konto löschen: persönliche Daten weg, Angaben bleiben anonym.
reset role;
delete from private.accounts where user_id in (:'a', :'b');
do $$ begin
  assert (select count(*) from public.votes) = 0;
  assert (select count(*) from public.favorites) = 0;
  assert (select count(*) from public.statements) = 2;
  assert (select count(*) from public.machines where created_by is null) = 1;
end $$;
\echo ALLE DATENBANKTESTS BESTANDEN
