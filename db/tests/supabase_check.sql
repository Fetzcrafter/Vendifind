insert into auth.users values ('00000000-0000-0000-0000-000000000002');
do $$ begin
  assert exists (select from public.profiles where id = '00000000-0000-0000-0000-000000000002'),
    'Profil wird angelegt';
  assert not has_table_privilege('anon', 'public.machines', 'insert'), 'anon darf nicht schreiben';
  assert not has_table_privilege('anon', 'public.votes', 'select'), 'anon sieht keine Stimmen';
  assert not has_column_privilege('anon', 'public.machines', 'created_by', 'select'), 'Ersteller geheim';
end $$;
set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
do $$ begin assert app.user_id() = '00000000-0000-0000-0000-000000000002'; end $$;
