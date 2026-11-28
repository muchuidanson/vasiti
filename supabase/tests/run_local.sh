#!/usr/bin/env bash
# Applies all migrations to a throwaway database on a local PostgreSQL server
# (with Supabase stubs) and runs the SQL tests. Uses the usual PG* env vars.
# Usage: supabase/tests/run_local.sh   (e.g. PGUSER=postgres)
set -euo pipefail
cd "$(dirname "$0")/.."
db="vasiti_test_$$"
createdb "$db"
trap 'dropdb --if-exists "$db"' EXIT
run() { psql -X -q -v ON_ERROR_STOP=1 -o /dev/null -d "$db" -f "$1"; }
run tests/supabase_stubs.sql
for f in migrations/*.sql; do run "$f"; done
for f in tests/*_test.sql; do echo "== $f"; run "$f"; done
echo "All SQL tests passed."
