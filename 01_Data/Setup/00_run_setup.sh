#!/usr/bin/env bash
source "$(dirname "$0")/../../05_SQL/common.sh"

# Select the safe path for a fresh import or an already populated source.
exists=$("${PSQL[@]}" -d postgres -Atc "SELECT count(*) FROM pg_database WHERE datname='wideworldimporters'" | tr -d '\r')
mode=setup
if [[ "$exists" == 1 ]]; then
    schemas=$("${PSQL[@]}" -d wideworldimporters -Atc "SELECT count(*) FROM pg_namespace WHERE nspname IN ('application','purchasing','sales','warehouse','website')" | tr -d '\r')
    if [[ "$schemas" != 0 ]]; then mode=repair; fi
fi

# Check the local distribution before loading it. Never overwrite source DDL.
raw=01_Data/Raw/wideworldimporters
for file in 01_schemas 02_sequences 03_tables 04_indexes 05_fkeys 06_views; do
    [[ -s "$raw/ddl/$file.sql" ]] || { echo "Missing $file.sql" >&2; exit 1; }
done
if [[ "$mode" == setup ]]; then
    shopt -s nullglob
    csvs=("$raw/data/"*.csv)
    [[ ${#csvs[@]} -eq 48 ]] || { echo 'Expected 48 source CSV files.' >&2; exit 1; }
fi
"${PSQL[@]}" -d postgres -v "$mode=1" -f 01_Data/Setup/00_Setup_and_Validation.sql
