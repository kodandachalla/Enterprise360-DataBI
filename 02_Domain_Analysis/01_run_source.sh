#!/usr/bin/env bash
source "$(dirname "$0")/../05_SQL/common.sh"
dir=02_Domain_Analysis
source "$dir/csv_exports.sh"

start_csv_export "$dir/Results"

# Translate the CSV comments to psql output commands. The SQL also runs in pgAdmin.
(
    cd "$work"
    awk '
        /^-- CSV: / { sub(/\r$/, ""); print "\\o " $3; next }
        { print }
    ' "$ROOT/$dir/01_Source_Data_Analysis.sql" |
        "${PSQL[@]}" -q -1 -d wideworldimporters --csv -P footer=off -f -
)

publish_csvs 12
