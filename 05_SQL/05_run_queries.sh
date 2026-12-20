#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="/c/Program Files/PostgreSQL/18/bin:$PATH"
export PGCLIENTENCODING=UTF8
unset PGPASSWORD
export PGPASSFILE="$(cygpath -w "$PWD/pgpass.conf")"
mkdir -p 07_Report
psql -X -h localhost -p 5432 -U postgres -d enterprise_360 -w \
  -v ON_ERROR_STOP=1 -P pager=off -f 05_SQL/05_Analytical_Queries.sql \
  2>&1 | tee 07_Report/Task_5_Query_Results.txt
echo 'SUCCESS: Seven analytical queries covering BQ1-BQ6 executed and results saved.'
