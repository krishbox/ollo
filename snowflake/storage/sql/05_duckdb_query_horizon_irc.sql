-- ============================================================================
-- 05_duckdb_query_horizon_irc.sql
-- Queries a Snowflake Horizon Catalog database via Iceberg REST (IRC)
-- Demonstrates centralized RLS & Dynamic PII Masking from external DuckDB
-- ============================================================================

install iceberg;
install httpfs;
load iceberg;
load httpfs;

create or replace secret sf_horizon_secret (
  type iceberg,
  token getenv('SF_HORIZON_PAT')
);

attach getenv('SF_HORIZON_CATALOG') as sf_cat (
  type iceberg,
  uri getenv('SF_HORIZON_IRC_URI'),
  secret sf_horizon_secret
);

select
  order_id,
  region,
  customer_email,
  order_total_aud,
  status,
  created_at
from sf_cat.sales.orders
order by order_id;
