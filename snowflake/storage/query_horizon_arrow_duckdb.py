#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#   "duckdb>=1.1.0",
#   "pyarrow>=15.0.0",
#   "snowflake-connector-python>=3.12.0",
# ]
# ///
"""
query_horizon_arrow_duckdb.py
Queries Snowflake Horizon's unified Secure View (global_edge_lakehouse.sales.orders)
using a role-scoped PAT from macOS Keychain, streams governed Apache Arrow batches
into local DuckDB, and runs local DuckDB queries with RLS & PII masking enforced.

Usage:
  ./query_horizon_arrow_duckdb.py pii
  ./query_horizon_arrow_duckdb.py global
  ./query_horizon_arrow_duckdb.py au
"""

import getpass
import subprocess
import sys

import duckdb
import snowflake.connector

ROLE_CONFIG = {
    "pii": ("PII_ADMIN", "ollo-sf-horizon-pat-pii"),
    "global": ("GLOBAL_EXEC", "ollo-sf-horizon-pat-global"),
    "au": ("AU_ANALYST", "ollo-sf-horizon-pat-au"),
}

ACCOUNT = "QGPMODG-ODB75844"
USER = "KRISH"
WAREHOUSE = "COMPUTE_WH"


def read_keychain_pat(service: str) -> str:
    return subprocess.check_output(
        ["security", "find-generic-password", "-a", getpass.getuser(), "-s", service, "-w"],
        text=True,
    ).strip()


def main() -> None:
    mode = sys.argv[1] if len(sys.argv) > 1 else "au"
    if mode not in ROLE_CONFIG:
        print(f"Unknown mode '{mode}'. Choose 'pii', 'global', or 'au'.")
        sys.exit(1)

    role, keychain_service = ROLE_CONFIG[mode]
    pat = read_keychain_pat(keychain_service)

    print(f"=== Connecting to Snowflake [{ACCOUNT}] as role [{role}] ===")
    conn = snowflake.connector.connect(
        account=ACCOUNT,
        user=USER,
        token=pat,
        authenticator="PROGRAMMATIC_ACCESS_TOKEN",
        role=role,
        warehouse=WAREHOUSE,
        enable_server_session_keep_alive_auto_detection=False,
    )
    try:
        cur = conn.cursor()
        cur.execute(
            """
            select order_id, region, customer_email, order_total_aud, status, created_at
            from global_edge_lakehouse.sales.orders
            order by order_id
            """
        )
        arrow_orders = cur.fetch_arrow_all()
    finally:
        conn.close()

    print("\n--- Governed rows streamed via Arrow into local DuckDB ---")
    duckdb.sql(
        "select order_id, region, customer_email, order_total_aud, status from arrow_orders order by order_id"
    ).show(max_width=140)

    print("--- Local DuckDB aggregation over governed Arrow table ---")
    duckdb.sql(
        """
        select
          region,
          count(*) as order_count,
          round(sum(order_total_aud), 2) as total_aud
        from arrow_orders
        group by region
        order by region
        """
    ).show()


if __name__ == "__main__":
    main()
