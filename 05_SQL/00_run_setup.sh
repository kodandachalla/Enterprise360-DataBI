#!/usr/bin/env bash
# Enterprise 360: one-command setup, repair and validation (Windows Git Bash).
# Save this file beside 00_Setup_and_Validation.sql in 05_SQL.
# From any directory: bash /path/to/05_SQL/run_setup.sh
# Credentials live in the private pgpass.conf at the project root.
set -euo pipefail
# Resolve paths relative to this script, not the terminal's working directory.
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
export PATH="/c/Program Files/PostgreSQL/18/bin:$PATH"
command -v psql >/dev/null || { echo 'PostgreSQL psql not found.' >&2; exit 1; }
SQL=05_SQL/00_Setup_and_Validation.sql
DDL=01_Data/Raw/wideworldimporters/ddl
DATA=01_Data/Raw/wideworldimporters/data
[[ -s "$SQL" ]] || { echo "Missing $SQL" >&2; exit 1; }
# Use native PostgreSQL authentication; never print or embed the password.
[[ -s pgpass.conf ]] || { echo 'Create pgpass.conf in the project root first (see instructions).' >&2; exit 1; }
# Protect credentials from new Git commits (does not untrack already committed files).
if ! grep -Fxq 'pgpass.conf' .gitignore 2>/dev/null; then
    printf '\n# Local PostgreSQL credentials\npgpass.conf\n' >> .gitignore
fi
unset PGPASSWORD
export PGPASSFILE="$(cygpath -w "$ROOT/pgpass.conf")"
# -w prevents prompts; -X ignores local psql startup scripts.
PSQL=(psql -X -w -h localhost -p 5432 -U postgres -v ON_ERROR_STOP=1)
# Check authentication before modifying any database or source files.
"${PSQL[@]}" -d postgres -Atc 'SELECT 1' >/dev/null
# Validate local prerequisites. Check each CSV named in the SQL script.
for f in 01_schemas.sql 02_sequences.sql 03_tables.sql 05_fkeys.sql; do
    [[ -s "$DDL/$f" ]] || { echo "Missing $DDL/$f" >&2; exit 1; }
done
shopt -s nullglob
csvs=("$DATA"/*.csv)
[[ ${#csvs[@]} -eq 48 ]] || { echo "Expected 48 CSV files; found ${#csvs[@]}." >&2; exit 1; }
while IFS= read -r f; do
    [[ -s "$f" ]] || { echo "Missing or empty CSV: $f" >&2; exit 1; }
done < <(sed -n "s/^[[:space:]]*\\\\copy .* FROM '\([^']*\)'.*/\1/p" "$SQL" | tr -d '\r')
# Restore the two known overwritten DDL files if their statement counts differ.
# Download only from the original public repository; preserve local originals.
BASE=https://raw.githubusercontent.com/NVIDIA/auto-ontology-eval/main/datasets/wideworldimporters/ddl
restore_ddl() {
    local name="$1" pattern="$2" expected="$3" dest="$DDL/$1" tmp count
    count=$(grep -Eic "$pattern" "$dest" 2>/dev/null || true)
    if [[ "$count" == "$expected" ]]; then return; fi
    echo "Restoring original $name from NVIDIA GitHub..."
    command -v curl >/dev/null || { echo 'curl missing; restore original DDL from your ZIP.' >&2; exit 1; }
    tmp=$(mktemp "$DDL/.download.XXXXXX")
    if ! curl --fail --silent --show-error --location "$BASE/$name" -o "$tmp"; then
        rm -f "$tmp"; echo 'Download failed; restore original DDL from your ZIP.' >&2; exit 1
    fi
    count=$(grep -Eic "$pattern" "$tmp" || true)
    if [[ "$count" != "$expected" ]]; then
        rm -f "$tmp"; echo 'Upstream DDL does not match expected statement count; restore from original ZIP.' >&2; exit 1
    fi
    if [[ -e "$dest" ]]; then cp -p "$dest" "$dest.backup.$(date +%Y%m%d%H%M%S)"; fi
    mv "$tmp" "$dest"
}
restore_ddl 04_indexes.sql '^[[:space:]]*CREATE[[:space:]]+(UNIQUE[[:space:]]+)?INDEX[[:space:]]' 96
restore_ddl 06_views.sql '^[[:space:]]*CREATE[[:space:]]+(OR[[:space:]]+REPLACE[[:space:]]+)?VIEW[[:space:]]' 3
# Choose setup for an absent/empty source; otherwise repair and validate.
# The SQL script refuses unexpected partial structures and never drops databases.
exists=$("${PSQL[@]}" -d postgres -Atc "SELECT count(*) FROM pg_database WHERE datname='wideworldimporters'" | tr -d '\r')
mode=setup
if [[ "$exists" == 1 ]]; then
    schemas=$("${PSQL[@]}" -d wideworldimporters -Atc "SELECT count(*) FROM pg_namespace WHERE nspname IN ('application','purchasing','sales','warehouse','website')" | tr -d '\r')
    if [[ "$schemas" != 0 ]]; then mode=repair; fi
fi
# Ensure warehouse exists even if the operational database was already loaded.
# In setup mode the SQL file creates it; repair mode needs it in place.
if [[ "$mode" == repair ]]; then
    printf "%s\n" "SELECT format('CREATE DATABASE %I', 'enterprise_360') WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname='enterprise_360')" '\gexec' | "${PSQL[@]}" -d postgres
    "${PSQL[@]}" -d enterprise_360 -c 'CREATE SCHEMA IF NOT EXISTS staging; CREATE SCHEMA IF NOT EXISTS dw; CREATE SCHEMA IF NOT EXISTS analytics;'
fi
echo "Running $mode mode..."
"${PSQL[@]}" -d postgres -v "$mode=1" -f "$SQL"
echo 'SUCCESS: setup/repair and validation completed.'
