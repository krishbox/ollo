#!/usr/bin/env zsh
set -euo pipefail

# ============================================================================
# setup_snowflake_horizon.sh
# Injects R2 credentials from macOS Keychain into sql/03_snowflake_horizon_setup.sql
# in a temporary file (cleaned up on exit) and executes it via Snowflake CLI.
#
# Usage:
#   ./setup_snowflake_horizon.sh [snow_connection_name]
#   Default connection: HLB13003
# ============================================================================

SCRIPT_DIR="${0:A:h}"
CONN="${1:-HLB13003}"
SQL_TEMPLATE="$SCRIPT_DIR/sql/03_snowflake_horizon_setup.sql"

for svc in "ollo-r2-catalog-token" "ollo-r2-s3-access-key-id" "ollo-r2-s3-secret-access-key"; do
  if ! security find-generic-password -a "$USER" -s "$svc" >/dev/null 2>&1; then
    echo "Error: Keychain item '$svc' not found."
    exit 1
  fi
done

R2_CAT_TOKEN="$(security find-generic-password -a "$USER" -s "ollo-r2-catalog-token" -w | tr -d '[:space:]')"
R2_S3_KEY_ID="$(security find-generic-password -a "$USER" -s "ollo-r2-s3-access-key-id" -w | tr -d '[:space:]')"
R2_S3_SECRET="$(security find-generic-password -a "$USER" -s "ollo-r2-s3-secret-access-key" -w | tr -d '[:space:]')"

TMP_SQL="$(mktemp /tmp/sf_horizon_XXXXXX.sql)"
trap 'rm -f "$TMP_SQL"' EXIT

python3 - "$SQL_TEMPLATE" "$TMP_SQL" "$R2_S3_KEY_ID" "$R2_S3_SECRET" "$R2_CAT_TOKEN" <<'PY'
import sys
src, dst, key_id, secret_key, cat_token = sys.argv[1:6]
with open(src, "r", encoding="utf-8") as f:
    sql = f.read()
sql = sql.replace("<r2_s3_access_key_id>", key_id)
sql = sql.replace("<r2_s3_secret_access_key>", secret_key)
sql = sql.replace("<r2_catalog_api_token>", cat_token)
with open(dst, "w", encoding="utf-8") as f:
    f.write(sql)
PY

echo "Executing 03_snowflake_horizon_setup.sql against Snowflake connection [$CONN]..."
snow sql -c "$CONN" -f "$TMP_SQL"
echo "Done!"
