#!/usr/bin/env bash
source "$(dirname "$0")/../05_SQL/common.sh"
dir=02_Domain_Analysis
source "$dir/csv_exports.sh"

# Reuse the two numbered queries from the source analysis as psql variables.
source_query() {
    awk -v n="$1" '
        /^-- Query [0-9]+:/ { active = ($3 == n ":"); next }
        active { sub(/;[[:space:]]*$/, ""); print }
    ' "$dir/01_Source_Data_Analysis.sql"
}

inventory=$(source_query 2)
fields=$(source_query 3)
start_csv_export "$dir/Data_Dictionary"
(
    cd "$work"
    "${PSQL[@]}" -q -d wideworldimporters \
        -v inventory="$inventory" -v fields="$fields" \
        -f "$ROOT/$dir/02_Data_Dictionary.sql"

    # Do not publish misleading filenames if the ETL selection has changed.
    gawk --csv '
        NR > 1 { available += $3; selected += $4 }
        END {
            if (NR - 1 != 14 || available != 177 || selected != 45) {
                print "Check the 14-table selection and the 177 available and 45 ETL columns." > "/dev/stderr"
                exit 1
            }
        }
    ' 03_14_Selected_Tables.csv

    # Check the combined dictionary covers all source tables and columns.
    gawk --csv '
        NR > 1 { seen[$1, $2] = 1 }
        END {
            if (length(seen) != 48 || NR - 1 != 557) {
                print "Expected 48 tables and 557 columns. Check the source database." > "/dev/stderr"
                exit 1
            }
        }
    ' 02_48_Source_Tables_557_Columns.csv
)

publish_csvs 7
