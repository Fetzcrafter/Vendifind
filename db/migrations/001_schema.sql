-- Vendifind: Tabellen. Läuft unverändert auf eigenem PostgreSQL und auf Supabase.
create extension if not exists postgis;

create type public.origin as enum ('operator', 'user', 'osm');
create type public.statement_kind as enum ('price', 'opening_hours', 'payment', 'description');

create table public.categories (
  code text primary key,
  adult boolean not null default false
);
create table public.category_labels (
  category text not null references public.categories on delete cascade,
  lang text not null check (lang ~ '^[a-z]{2,3}(-[A-Z]{2})?$'),
  label text not null,
  primary key (category, lang)
);
insert into public.categories (code, adult) values
  ('snack', false), ('drinks', false), ('food', false), ('kiosk', false), ('shop', false),
  ('tobacco', true), ('vape', true), ('atm', false), ('universal', false);
insert into public.category_labels (category, lang, label) values
  ('snack', 'de', 'Snack'), ('drinks', 'de', 'Getränke'), ('food', 'de', 'Lebensmittel'),
  ('kiosk', 'de', 'Kiosk'), ('shop', 'de', '24/7-Laden'), ('tobacco', 'de', 'Tabak 18+'),
  ('vape', 'de', 'Vape 18+'), ('atm', 'de', 'Geld'), ('universal', 'de', 'Universal');

create table public.profiles (
  id uuid primary key,
  display_name text check (char_length(display_name) between 1 and 40),
  is_admin boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.operators (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 80),
  country_code text check (country_code ~ '^[A-Z]{2}$')
);
create table public.operator_members (
  operator_id uuid not null references public.operators on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  primary key (operator_id, user_id)
);

create table public.machines (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 60),
  category text not null references public.categories,
  location geography(point, 4326) not null,
  country_code text check (country_code ~ '^[A-Z]{2}$'),
  origin public.origin not null default 'user',
  operator_id uuid references public.operators on delete set null,  -- gesetzt = Betreiber bestätigt
  created_by uuid references public.profiles on delete set null,
  osm_type text check (osm_type in ('node', 'way', 'relation')),
  osm_id bigint,
  status text not null default 'active' check (status in ('active', 'hidden', 'removed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (osm_type, osm_id),
  check ((osm_type is null) = (osm_id is null))
);
create index machines_location_idx on public.machines using gist (location);

-- Jede einzelne Angabe zu einem Automaten, mit Herkunft.
create table public.statements (
  id uuid primary key default gen_random_uuid(),
  machine_id uuid not null references public.machines on delete cascade,
  kind public.statement_kind not null,
  origin public.origin not null default 'user',
  product_name text check (char_length(product_name) between 1 and 60),
  price_minor integer check (price_minor between 0 and 100000000),  -- in Cent
  currency text check (currency ~ '^[A-Z]{3}$'),
  value text check (char_length(value) between 1 and 300),
  lang text check (lang ~ '^[a-z]{2,3}(-[A-Z]{2})?$'),
  created_by uuid references public.profiles on delete set null,
  created_at timestamptz not null default now(),
  hidden_at timestamptz,
  check (case when kind = 'price'
    then num_nonnulls(product_name, price_minor, currency) = 3 and value is null
    else num_nonnulls(product_name, price_minor, currency) = 0 and value is not null end)
);
create index statements_machine_idx on public.statements (machine_id);

create table public.votes (
  statement_id uuid not null references public.statements on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  value smallint not null check (value in (-1, 1)),
  created_at timestamptz not null default now(),
  primary key (statement_id, user_id)  -- eine Stimme pro Konto und Angabe
);

create table public.favorites (
  user_id uuid not null references public.profiles on delete cascade,
  machine_id uuid not null references public.machines on delete cascade,
  primary key (user_id, machine_id)
);

create table public.machine_reports (
  id uuid primary key default gen_random_uuid(),
  machine_id uuid not null references public.machines on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  kind text not null check (kind in ('empty', 'defect', 'gone', 'other')),
  note text check (char_length(note) <= 300),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);
create unique index machine_reports_open_idx
  on public.machine_reports (machine_id, user_id, kind) where resolved_at is null;

create table public.photos (
  id uuid primary key default gen_random_uuid(),
  machine_id uuid not null references public.machines on delete cascade,
  uploaded_by uuid references public.profiles on delete set null,
  path text not null unique check (char_length(path) <= 300),
  -- Ob Fotos erst freigegeben werden, ist noch offen. Vorerst: erst nach Freigabe sichtbar.
  status text not null default 'pending' check (status in ('pending', 'visible', 'hidden')),
  created_at timestamptz not null default now()
);
create table public.photo_reports (
  photo_id uuid not null references public.photos on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  reason text not null check (char_length(reason) between 1 and 300),
  created_at timestamptz not null default now(),
  primary key (photo_id, user_id)
);
