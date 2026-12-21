#!/usr/bin/env bash
source "$(dirname "$0")/../01_Data/Setup/common.sh" || exit 1
dir=02_Domain_Analysis

# Save one complete report and keep the previous one if a query fails.
mkdir -p "$dir/Results"
out="$dir/Results/Task_1_Query_Results.txt"
temp=$(mktemp "$out.XXXXXX")
trap 'rm -f -- "$temp"' EXIT

# Show the query headings in psql while keeping the SQL usable in pgAdmin.
awk '/^-- Q[0-9]+ - / { print "\\echo " substr($0, 4) } { print }' \
    "$dir/01_Source_Data_Analysis.sql" |
    "${PSQL[@]}" -q -1 -d wideworldimporters -f - |
    sed 's/[[:space:]]*$//' | tee "$temp"
mv "$temp" "$out"
