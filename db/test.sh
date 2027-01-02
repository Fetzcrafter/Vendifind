#!/usr/bin/env bash
# Legt zwei Wegwerf-Datenbanken an und prüft das Schema. Braucht PostgreSQL mit PostGIS
# und die üblichen PG*-Variablen (PGHOST, PGUSER, PGPASSWORD).
set -euo pipefail
cd "$(dirname "$0")"
run() { psql -X -q -v ON_ERROR_STOP=1 -d "$1" -f "$2" >/dev/null; }

dropdb --if-exists vf_self; createdb vf_self
for f in platform/selfhosted.sql migrations/*.sql platform/selfhosted_accounts.sql platform/selfhosted_sessions.sql platform/selfhosted_details.sql; do run vf_self "$f"; done
psql -X -q -v ON_ERROR_STOP=1 -d vf_self -f tests/selfhosted_test.sql

dropdb --if-exists vf_supa; createdb vf_supa
for f in tests/supabase_stub.sql platform/supabase.sql migrations/*.sql platform/supabase_accounts.sql tests/supabase_check.sql; do run vf_supa "$f"; done
echo "SUPABASE-NACHBILDUNG BESTANDEN"
