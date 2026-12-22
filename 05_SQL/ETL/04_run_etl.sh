#!/usr/bin/env bash
source "$(dirname "$0")/../../01_Data/Setup/common.sh" || exit 1

# Reject unknown arguments before starting a full refresh.
if (( $# > 0 )) && [[ $# != 1 || $1 != --report-only ]]; then
    echo "Usage: bash 05_SQL/ETL/04_run_etl.sh [--report-only]" >&2
    exit 2
fi

mkdir -p 05_SQL/Results
out="$ROOT/05_SQL/Results/Task_4_ETL_Results.txt"
temp=$(mktemp "$out.XXXXXX")
trap 'rm -f -- "$temp"' EXIT

# Display each step and append its output to the same report. With pipefail,
# an error from psql stops the script even when tee succeeds.
run_etl_step() {
    echo "Task 4 - $1" | tee -a "$temp"
    shift
    "${PSQL[@]}" "$@" | sed 's/[[:space:]]*$//' | tee -a "$temp"
}

if [[ ${1:-} == --report-only ]]; then
    # Read the committed warehouse without extracting or replacing any rows.
    run_etl_step "Current warehouse snapshot (read-only)" -q -d enterprise_360 \
        -1 -c 'SET TRANSACTION READ ONLY' -f 05_SQL/ETL/04_ETL_Results.sql
else
    # Keep intermediate CSVs private. A failed extraction must stop before loading.
    work=$(mktemp -d)
    trap 'rm -f -- "$temp" "$work"/*.csv; rmdir "$work"' EXIT
    etl=$(cygpath -m "$ROOT/05_SQL/ETL")
    (
        cd "$work"
        run_etl_step "Source extraction" -d wideworldimporters -f "$etl/04_Extract_Source.sql"
        run_etl_step "Warehouse refresh and validation" -d enterprise_360 -f "$etl/04_Physical_Design_ETL.sql"
    )
fi

# Publish only after every command succeeds, preserving the previous report on failure.
mv "$temp" "$out"
echo "Saved: 05_SQL/Results/Task_4_ETL_Results.txt"
