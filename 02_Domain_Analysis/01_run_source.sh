#!/usr/bin/env bash
source "$(dirname "$0")/../05_SQL/common.sh"

# Profile the operational tables before building the warehouse.
"${PSQL[@]}" -d wideworldimporters -f 02_Domain_Analysis/01_Source_Data_Analysis.sql
