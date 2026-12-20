#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="/c/Program Files/PostgreSQL/18/bin:$PATH"

export PGPASSFILE="$(cygpath -w "$PWD/pgpass.conf")"

psql -X -h localhost -p 5432 -U postgres \
-d wideworldimporters -w -v ON_ERROR_STOP=1 \
-P pager=off \
-f 05_SQL/01_Source_Data_Analysis.sql