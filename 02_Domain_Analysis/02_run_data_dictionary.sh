#!/usr/bin/env bash
source "$(dirname "$0")/../01_Data/Setup/common.sh" || exit 1
dir=02_Domain_Analysis
source "$dir/csv_exports.sh"

start_csv_export "$dir/Data_Dictionary"
(
    cd "$work"
    "${PSQL[@]}" -q -d wideworldimporters -f "$ROOT/$dir/02_Data_Dictionary.sql"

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
