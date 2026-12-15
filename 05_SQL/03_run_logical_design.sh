#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/.."

export PATH="/c/Program Files/PostgreSQL/18/bin:$PATH"

unset PGPASSWORD
export PGPASSFILE="$(cygpath -w "$PWD/pgpass.conf")"

psql -X \
    -h localhost \
    -p 5432 \
    -U postgres \
    -d enterprise_360 \
    -w \
    -v ON_ERROR_STOP=1 \
    -P pager=off \
    -f 05_SQL/03_Logical_Design_Sample.sql

echo "SUCCESS: Logical design sample executed."
