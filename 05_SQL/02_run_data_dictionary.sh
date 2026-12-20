#!/usr/bin/env bash

# ========================================================
# PROJECT: Enterprise 360
# TASK: Domain Analysis
# STEP: 7.5 - Generate Source Data Dictionary
# ========================================================

set -euo pipefail

# Locate the main project folder.
cd "$(dirname "$0")/.."

# Configure PostgreSQL.
export PATH="/c/Program Files/PostgreSQL/18/bin:$PATH"

# Configure automatic authentication.
unset PGPASSWORD
export PGPASSFILE="$(cygpath -w "$PWD/pgpass.conf")"

# Create the output folder if it does not exist.
mkdir -p 02_Domain_Analysis

# Existing source analysis SQL file.
SQL_FILE="05_SQL/01_Source_Data_Analysis.sql"

# Common PostgreSQL connection options.
PSQL=(
    psql
    -X
    -h localhost
    -p 5432
    -U postgres
    -d wideworldimporters
    -w
    -v ON_ERROR_STOP=1
    --csv
    -P footer=off
)


# Use the same selection and column definitions as the analysis.
query() {
    awk -v n="$1" '
        /^-- Query [0-9]+:/ { active = ($3 == n ":") }
        active { print }
    ' "$SQL_FILE"
}

scope=$(query 2 | sed 's/;[[:space:]]*$//')
dictionary=$(query 3)
[[ "$scope" == *"AS selected"* && "$dictionary" == *"TRUE AS etl_only"* ]] || {
    echo "Missing table selection or dictionary." >&2
    exit 1
}

export_csv() {
    local output="02_Domain_Analysis/$1.csv"
    "${PSQL[@]}" -c "$2" > "$output.tmp"
    test "$(wc -l < "$output.tmp")" -gt 1
    mv "$output.tmp" "$output"
    echo "Created: $output"
}

export_csv WWI_ETL_Columns "$dictionary"
export_csv WWI_All_Source_Columns "${dictionary/TRUE AS etl_only/FALSE AS etl_only}"

prefix="WITH selected AS (
$scope
)"

export_csv Source_Data_Dictionary "$prefix
SELECT
    table_schema,
    table_name,
    ordinal_position,
    column_name,
    data_type,
    character_maximum_length,
    numeric_precision,
    numeric_scale,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE (table_schema, table_name) IN (SELECT * FROM selected)
ORDER BY table_schema, table_name, ordinal_position;"

export_csv Source_Primary_Keys "$prefix
SELECT
    ns.nspname AS schema_name,
    t.relname AS table_name,
    c.conname AS constraint_name,
    pg_get_constraintdef(c.oid)
        AS primary_key_definition
FROM pg_constraint AS c
INNER JOIN pg_class AS t
    ON c.conrelid = t.oid
INNER JOIN pg_namespace AS ns
    ON t.relnamespace = ns.oid
WHERE c.contype = 'p'
    AND (ns.nspname, t.relname) IN (SELECT * FROM selected)
ORDER BY
    schema_name,
    table_name;"

export_csv Source_Foreign_Keys "$prefix
SELECT
    ns.nspname AS source_schema,
    src.relname AS source_table,
    nt.nspname AS referenced_schema,
    tgt.relname AS referenced_table,
    c.conname AS constraint_name,
    pg_get_constraintdef(c.oid)
        AS foreign_key_definition,
    c.convalidated AS is_validated
FROM pg_constraint AS c
INNER JOIN pg_class AS src
    ON c.conrelid = src.oid
INNER JOIN pg_namespace AS ns
    ON src.relnamespace = ns.oid
INNER JOIN pg_class AS tgt
    ON c.confrelid = tgt.oid
INNER JOIN pg_namespace AS nt
    ON tgt.relnamespace = nt.oid
WHERE c.contype = 'f'
    AND (ns.nspname, src.relname) IN (SELECT * FROM selected)
ORDER BY
    source_schema,
    source_table,
    constraint_name;"

export_csv Source_Table_Inventory "$prefix
SELECT
    schemaname AS schema_name,
    relname AS table_name,
    n_live_tup AS estimated_records,
    CASE
        WHEN (schemaname, relname) IN (SELECT * FROM selected) THEN 'SELECTED'
        WHEN RIGHT(relname, 8) = '_archive'
        THEN 'ARCHIVE'
        ELSE 'NOT SELECTED'
    END AS project_usage
FROM pg_stat_user_tables
WHERE schemaname IN (
    'application',
    'sales',
    'purchasing',
    'warehouse'
)
ORDER BY
    schema_name,
    table_name;"
