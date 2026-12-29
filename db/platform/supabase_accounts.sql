-- Nur Supabase, nach den Migrationen: Profil zu jedem neuen Konto.
alter table public.profiles
  add constraint profiles_account_fk foreign key (id) references auth.users on delete cascade;

create function app.new_profile() returns trigger
  language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id) values (new.id);
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function app.new_profile();
