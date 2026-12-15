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

# Extract and execute a numbered query.
export_query() {

    local query_number="$1"
    local output_file="$2"

    awk -v n="$query_number" '
        /^-- Query [0-9]+:/ {
            if (found) exit
            if ($0 ~ ("^-- Query " n ":")) {
                found = 1
            }
        }

        found { print }
    ' "$SQL_FILE" |
    "${PSQL[@]}" > "${output_file}.tmp"

    # Ensure output is not empty.
    test -s "${output_file}.tmp"

    mv "${output_file}.tmp" "$output_file"

    echo "Created: $output_file"
}

# Export the four documentation queries.
export_query 31 \
    "02_Domain_Analysis/Source_Data_Dictionary.csv"

export_query 32 \
    "02_Domain_Analysis/Source_Primary_Keys.csv"

export_query 33 \
    "02_Domain_Analysis/Source_Foreign_Keys.csv"

export_query 34 \
    "02_Domain_Analysis/Source_Table_Inventory.csv"

echo "SUCCESS: Source documentation generated."