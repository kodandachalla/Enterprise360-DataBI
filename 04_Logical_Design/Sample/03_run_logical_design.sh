#!/usr/bin/env bash
source "$(dirname "$0")/../../01_Data/Setup/common.sh" || exit 1

# The sample uses three real invoices, so the warehouse must be loaded first.
"${PSQL[@]}" -d enterprise_360 -f 04_Logical_Design/Sample/03_Logical_Design_Sample.sql
