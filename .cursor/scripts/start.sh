#!/usr/bin/env bash
# Per-boot startup: launch SQL Server and (idempotently) seed the northwind
# database the AdoDataReader console app expects. Reaches a clear ready state
# and returns, leaving sqlservr running in the background.
set -euo pipefail

# Local, non-production dev credential for the ephemeral SQL Server instance.
# Override by exporting MSSQL_SA_PASSWORD as an environment secret.
export MSSQL_SA_PASSWORD="${MSSQL_SA_PASSWORD:-Str0ngPassw0rd7}"
SQLCMD="/opt/mssql-tools18/bin/sqlcmd"
SEED="$(cd "$(dirname "$0")" && pwd)/seed.sql"

if [ ! -x /opt/mssql/bin/sqlservr ]; then
  echo "SQL Server is not installed; run .cursor/scripts/install.sh first." >&2
  exit 1
fi

if ! pgrep -x sqlservr >/dev/null; then
  echo "==> Starting SQL Server"
  sudo -u mssql env \
    ACCEPT_EULA=Y \
    MSSQL_SA_PASSWORD="${MSSQL_SA_PASSWORD}" \
    MSSQL_PID=Developer \
    nohup /opt/mssql/bin/sqlservr >/var/tmp/mssql.log 2>&1 &
fi

echo "==> Waiting for SQL Server to accept connections"
for _ in $(seq 1 90); do
  if "${SQLCMD}" -S 127.0.0.1,1433 -U sa -P "${MSSQL_SA_PASSWORD}" -C -l 2 \
      -Q "SELECT 1" >/dev/null 2>&1; then
    ready=1
    break
  fi
  sleep 2
done

if [ "${ready:-0}" != "1" ]; then
  echo "SQL Server did not become ready in time; see /var/tmp/mssql.log" >&2
  exit 1
fi

echo "==> Seeding northwind database (idempotent)"
"${SQLCMD}" -S 127.0.0.1,1433 -U sa -P "${MSSQL_SA_PASSWORD}" -C -i "${SEED}"

echo "==> SQL Server is ready on 127.0.0.1,1433 (database: northwind)"
