#!/usr/bin/env bash
source "$(dirname "$0")/../../01_Data/Setup/common.sh" || exit 1

# Publish only complete results. A failed query leaves the previous report intact.
mkdir -p 05_SQL/Results
out=05_SQL/Results/Task_5_Query_Results.txt
temp=$(mktemp "$out.XXXXXX")
trap 'rm -f -- "$temp"' EXIT
"${PSQL[@]}" -d enterprise_360 -f 05_SQL/Queries/05_Analytical_Queries.sql | tee "$temp"
mv "$temp" "$out"
