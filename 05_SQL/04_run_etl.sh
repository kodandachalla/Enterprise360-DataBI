#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="/c/Program Files/PostgreSQL/18/bin:$PATH"
# Ensure UTF-8 encoding for PostgreSQL connections
export PGCLIENTENCODING=UTF8
unset PGPASSWORD
export PGPASSFILE="$(cygpath -w "$PWD/pgpass.conf")"
root="$PWD"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
PSQL=(psql -X -h localhost -p 5432 -U postgres -w -v ON_ERROR_STOP=1 -P pager=off)
echo 'Extracting source data...'
"${PSQL[@]}" -d wideworldimporters -f "$(cygpath -w "$root/05_SQL/04_Extract_Source.sql")"
echo 'Creating and loading warehouse...'
"${PSQL[@]}" -d enterprise_360 -f "$(cygpath -w "$root/05_SQL/04_Physical_Design_ETL.sql")"
echo 'SUCCESS: Warehouse created, loaded and validated.'
