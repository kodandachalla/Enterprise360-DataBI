#!/usr/bin/env bash
source "$(dirname "$0")/../05_SQL/common.sh"

# Use the same table and column selection as the source profiling script.
SQL_FILE=02_Domain_Analysis/01_Source_Data_Analysis.sql
OUT=02_Domain_Analysis/Data_Dictionary
mkdir -p "$OUT"
PSQL+=(-d wideworldimporters --csv -P footer=off)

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
    local output="$OUT/$1.csv"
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

# Count actual rows. Statistics can report zero after a server restart.
# PostgreSQL quotes the schema and table identifiers for each SELECT.
counts=$("${PSQL[@]}" -Atc "
SELECT string_agg(format(
    'SELECT %L AS schema_name, %L AS table_name, count(*) AS records FROM %I.%I',
    table_schema, table_name, table_schema, table_name), ' UNION ALL ')
FROM information_schema.tables
WHERE table_type = 'BASE TABLE'
  AND table_schema IN ('application','sales','purchasing','warehouse');")

export_csv Source_Table_Inventory "$prefix, inventory AS ($counts)
SELECT schema_name, table_name, records,
       CASE WHEN (schema_name, table_name) IN (SELECT * FROM selected) THEN 'SELECTED'
            WHEN right(table_name, 8) = '_archive' THEN 'ARCHIVE'
            ELSE 'NOT SELECTED' END AS project_usage
FROM inventory
ORDER BY schema_name, table_name;"
