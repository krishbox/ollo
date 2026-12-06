#!/usr/bin/env zsh
set -euo pipefail

# ============================================================================
# query_horizon_with_duckdb.sh
# Connects DuckDB to Snowflake Horizon's Iceberg REST Catalog (/polaris/api/catalog)
# using a role-scoped Snowflake PAT from macOS Keychain.
#
# Usage:
#   ./query_horizon_with_duckdb.sh [au|global] [au_edge_lakehouse|us_edge_lakehouse|eu_edge_lakehouse]
#   Example (Australia analyst reading US catalog via Horizon):
#     ./query_horizon_with_duckdb.sh au us_edge_lakehouse
#   Example (Global exec reading US catalog via Horizon):
#     ./query_horizon_with_duckdb.sh global us_edge_lakehouse
# ============================================================================

SCRIPT_DIR="${0:A:h}"
ROLE_KEY="${1:-au}"
CATALOG_DB="${2:-us_edge_lakehouse}"
IRC_URI="${SF_HORIZON_IRC_URI:-https://qgpmodg-odb75844.snowflakecomputing.com/polaris/api/catalog}"

case "$ROLE_KEY" in
  au)
    KEYCHAIN_SERVICE="ollo-sf-horizon-pat-au"
    ;;
  global)
    KEYCHAIN_SERVICE="ollo-sf-horizon-pat-global"
    ;;
  *)
    echo "Unknown role key '$ROLE_KEY'. Choose 'au' or 'global'."
    exit 1
    ;;
esac

if ! security find-generic-password -a "$USER" -s "$KEYCHAIN_SERVICE" >/dev/null 2>&1; then
  echo "Error: Keychain item '$KEYCHAIN_SERVICE' not found."
  exit 1
fi

echo "=== Querying Snowflake Horizon IRC [$CATALOG_DB] as role [$ROLE_KEY] ==="

SF_HORIZON_PAT="$(security find-generic-password -a "$USER" -s "$KEYCHAIN_SERVICE" -w | tr -d '[:space:]')" \
SF_HORIZON_CATALOG="$CATALOG_DB" \
SF_HORIZON_IRC_URI="$IRC_URI" \
/opt/homebrew/bin/duckdb < "$SCRIPT_DIR/sql/05_duckdb_query_horizon_irc.sql"
