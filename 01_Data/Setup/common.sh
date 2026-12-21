# Shared by the Git Bash launchers. Resolve paths from this file, wherever Bash started.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"
export PATH="/c/Program Files/PostgreSQL/18/bin:$PATH"
export PGCLIENTENCODING=UTF8
if [[ -z "${PGPASSFILE:-}" && -f .local/pgpass.conf ]]; then
    export PGPASSFILE="$(cygpath -w "$ROOT/.local/pgpass.conf")"
fi
# Stop on the first SQL error. Use the same connection for every project stage.
PSQL=(psql -X -w -h localhost -p "${PGPORT:-5432}" -U postgres -v ON_ERROR_STOP=1 -P pager=off)
