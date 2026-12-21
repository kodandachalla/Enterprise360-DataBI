#!/usr/bin/env bash
source "$(dirname "$0")/../../01_Data/Setup/common.sh" || exit 1

# Keep the intermediate CSVs private to this run, even on a failed load.
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
etl=$(cygpath -m "$ROOT/05_SQL/ETL")
"${PSQL[@]}" -d wideworldimporters -f "$etl/04_Extract_Source.sql"
"${PSQL[@]}" -d enterprise_360 -f "$etl/04_Physical_Design_ETL.sql"
