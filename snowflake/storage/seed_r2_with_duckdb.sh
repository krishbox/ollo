#!/usr/bin/env zsh
set -euo pipefail

# ============================================================================
# seed_r2_with_duckdb.sh
# Connects DuckDB to regional Cloudflare R2 Data Catalogs and runs SQL scripts.
#
# Environment variables (loaded automatically by direnv from .envrc / .env):
#   R2_CATALOG_URI_{AU,US,EU} : Cloudflare R2 Data Catalog URI per region
#   R2_WAREHOUSE_{AU,US,EU}   : Cloudflare R2 Data Catalog Warehouse Name
#
# Secret retrieval:
#   Reads R2 API Token from macOS Keychain service 'ollo-r2-catalog-token'
#
# Usage:
#   cd snowflake/storage && ./seed_r2_with_duckdb.sh [seed|verify] [all|au|us|eu]
#   (or from repo root: direnv exec snowflake/storage ./snowflake/storage/seed_r2_with_duckdb.sh seed all)
# ============================================================================

SCRIPT_DIR="${0:A:h}"
MODE="${1:-seed}"
REGION="${2:-all}"
KEYCHAIN_SERVICE="ollo-r2-catalog-token"

# If invoked from outside snowflake/storage (before direnv hook triggered), activate via direnv
if [[ -z "${R2_CATALOG_URI_AU:-}" || -z "${R2_WAREHOUSE_AU:-}" ]] && command -v direnv >/dev/null 2>&1 && [[ -z "${_DIRENV_WRAPPED:-}" ]]; then
  exec env _DIRENV_WRAPPED=1 direnv exec "$SCRIPT_DIR" "$0" "$@"
fi

if ! security find-generic-password -a "$USER" -s "$KEYCHAIN_SERVICE" >/dev/null 2>&1; then
  echo "Error: Keychain item '$KEYCHAIN_SERVICE' not found."
  echo "Store your Cloudflare R2 Catalog API token in macOS Keychain first by running:"
  echo "  security add-generic-password -U -a \"\$USER\" -s \"$KEYCHAIN_SERVICE\" -w"
  exit 1
fi

R2_TOKEN="$(security find-generic-password -a "$USER" -s "$KEYCHAIN_SERVICE" -w | tr -d '[:space:]')"

run_region() {
  local reg="$1"
  local uri=""
  local wh=""
  local sql_file=""

  case "$reg" in
    au)
      uri="${R2_CATALOG_URI_AU:?Error: R2_CATALOG_URI_AU not set}"
      wh="${R2_WAREHOUSE_AU:?Error: R2_WAREHOUSE_AU not set}"
      ;;
    us)
      uri="${R2_CATALOG_URI_US:?Error: R2_CATALOG_URI_US not set}"
      wh="${R2_WAREHOUSE_US:?Error: R2_WAREHOUSE_US not set}"
      ;;
    eu)
      uri="${R2_CATALOG_URI_EU:?Error: R2_CATALOG_URI_EU not set}"
      wh="${R2_WAREHOUSE_EU:?Error: R2_WAREHOUSE_EU not set}"
      ;;
    *)
      echo "Unknown region '$reg'. Choose 'all', 'au', 'us', or 'eu'."
      exit 1
      ;;
  esac

  if [[ "$MODE" == "seed" ]]; then
    sql_file="$SCRIPT_DIR/sql/01_seed_${reg}.sql"
  elif [[ "$MODE" == "verify" ]]; then
    sql_file="$SCRIPT_DIR/sql/02_verify_r2_iceberg.sql"
  else
    echo "Unknown mode '$MODE'. Choose 'seed' or 'verify'."
    exit 1
  fi

  echo "=== Running DuckDB ($MODE) for region [$reg] against warehouse: $wh ==="
  R2_API_TOKEN="$R2_TOKEN" \
  R2_CATALOG_URI="$uri" \
  R2_WAREHOUSE="$wh" \
  /opt/homebrew/bin/duckdb < "$sql_file"
}

if [[ "$REGION" == "all" ]]; then
  for r in au us eu; do
    run_region "$r"
  done
else
  run_region "$REGION"
fi

echo "Done!"
