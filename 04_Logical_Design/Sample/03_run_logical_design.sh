#!/usr/bin/env bash
source "$(dirname "$0")/../../05_SQL/common.sh"

# The sample uses three real invoices, so the warehouse must be loaded first.
"${PSQL[@]}" -d enterprise_360 -f 04_Logical_Design/Sample/03_Logical_Design_Sample.sql
