-- ============================================================================
-- 02_verify_r2_iceberg.sql
-- Read-only verification against a regional Cloudflare R2 Data Catalog
-- ============================================================================

install iceberg;
install httpfs;
load iceberg;
load httpfs;

create or replace secret r2_catalog_secret (
  type iceberg,
  token getenv('R2_API_TOKEN')
);

attach getenv('R2_WAREHOUSE') as r2_cat (
  type iceberg,
  uri getenv('R2_CATALOG_URI'),
  secret r2_catalog_secret
);

show all tables;

select
  order_id,
  region,
  customer_email,
  order_total_aud,
  status,
  created_at
from r2_cat.sales.orders
order by order_id;

select
  region,
  event_type,
  count(*) as event_count,
  round(avg(latency_ms), 1) as avg_latency_ms
from r2_cat.sales.edge_events
group by region, event_type
order by region, event_type;
