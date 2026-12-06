# Zero-Egress, Zero-ETL Global Edge Lakehouse (`snowflake/storage/`)

End-to-end setup demonstrating **DuckDB** creating and seeding Apache Iceberg tables directly on **Cloudflare R2 Data Catalog**, followed by **Snowflake Horizon Catalog** attaching unified **Row-Level Security (RLS)** and **Dynamic Data Masking** on top via `S3COMPAT` and `ICEBERG_REST`.

---

## 1. Prerequisites & Environment Configuration

1. Ensure **R2 Data Catalog** is enabled on your Cloudflare R2 bucket (**R2 Object Storage** $\rightarrow$ select bucket $\rightarrow$ **Settings** $\rightarrow$ **R2 Data Catalog** $\rightarrow$ **Enable**).
2. Store your Cloudflare **R2 API Token** (**Admin Read & Write** permissions) in macOS Keychain:
   ```bash
   security add-generic-password -U -a "$USER" -s "ollo-r2-catalog-token" -w
   ```
3. Non-secret catalog configuration (`R2_BUCKET_NAME`, `R2_S3_ENDPOINT`, `R2_CATALOG_URI`, `R2_WAREHOUSE`) lives in `.env` (gitignored; see [`.env.example`](./.env.example)) and is activated automatically by `direnv` via `.envrc`:
   ```bash
   direnv allow snowflake/storage
   ```

---

## 2. Create & Seed Iceberg Tables in R2 Using DuckDB

Run from the repository root with `R2_CATALOG_URI` and `R2_WAREHOUSE` set in your environment:

```bash
./snowflake/storage/seed_r2_with_duckdb.sh seed
```

This creates the `sales` namespace in your R2 Data Catalog and populates two Iceberg tables:
* **`sales.orders`** — 8 curated multi-region (`EU`, `US`, `APAC`, `AU`) orders with PII `customer_email`, `status`, and `ai_risk_score` for live DML (`SELECT` / `INSERT` / `UPDATE` / `DELETE`) and governance demos.
* **`sales.edge_events`** — 500 synthetic global edge events (`FRA`, `IAD`, `SIN`, `SYD` PoPs) for AI feature pipelines and compaction demos.

---

## 3. Verify Iceberg Tables & Snapshots From DuckDB

```bash
./snowflake/storage/seed_r2_with_duckdb.sh verify
```

---

## 4. Attach Snowflake Horizon Governance (`sql/03_snowflake_horizon_setup.sql`)

Execute [`sql/03_snowflake_horizon_setup.sql`](./sql/03_snowflake_horizon_setup.sql) using Snowflake CLI templating (`snow sql -f snowflake/storage/sql/03_snowflake_horizon_setup.sql --enable-templating ALL`) to:
1. Register Cloudflare R2 as an `S3COMPAT` External Volume.
2. Link R2 Data Catalog into Horizon via `LINKED_CATALOG` (`ICEBERG_REST`) so `sales.orders` and `sales.edge_events` are auto-discovered with zero data copies.
3. Attach `regional_rls_policy` (Row Access Policy) and `email_pii_mask` (Dynamic Data Masking) so external engines querying through Horizon's IRC endpoint inherit centralized security.
