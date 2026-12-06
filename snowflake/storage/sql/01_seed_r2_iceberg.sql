-- ============================================================================
-- 01_seed_r2_iceberg.sql
-- Creates and populates Apache Iceberg tables in Cloudflare R2 Data Catalog
-- using DuckDB (iceberg + httpfs extensions).
--
-- Expected runtime environment variables (injected securely by seed_r2_with_duckdb.sh):
--   R2_API_TOKEN    : Cloudflare R2 API Token (Admin Read & Write / Catalog permissions)
--   R2_WAREHOUSE    : Cloudflare R2 Data Catalog Warehouse Name (e.g. <account_id>_<bucket>)
--   R2_CATALOG_URI  : Cloudflare R2 Data Catalog URI (e.g. https://catalog.cloudflarestorage.com/<account_id>/<bucket>)
-- ============================================================================

.bail on
load httpfs;
load iceberg;

-- 1. Authenticate to Cloudflare R2 Data Catalog (in-memory session secret only)
create secret r2_catalog_secret (
  type iceberg,
  token getenv('R2_API_TOKEN')
);

-- 2. Attach Cloudflare R2 Data Catalog via standard Iceberg REST protocol
attach getenv('R2_WAREHOUSE') as r2_lakehouse (
  type iceberg,
  secret r2_catalog_secret,
  uri getenv('R2_CATALOG_URI')
);

-- 3. Create namespace matching the talk demo (sales)
create schema if not exists r2_lakehouse.sales;

-- 4. Create Table 1: Curated Orders table (for live select / insert / update / delete + RLS & PII masking)
create table if not exists r2_lakehouse.sales.orders (
  order_id         integer,
  customer_email   varchar,
  region           varchar,
  product_category varchar,
  order_total      decimal(10, 2),
  status           varchar,
  ai_risk_score    double,
  created_at       timestamp
);

-- Seed multi-region orders (EU, US, APAC, AU) with PII emails to demonstrate Horizon RLS + Masking
insert into r2_lakehouse.sales.orders values
  (1001, 'alice.mueller@acme.de',     'EU',   'AI Compute Credits',  450.00,  'processing',     0.08, timestamp '2026-12-01 09:15:00'),
  (1002, 'bob.carter@globex.com',     'US',   'Edge Sensor Kit',     890.00,  'shipped',        0.14, timestamp '2026-12-01 10:22:00'),
  (1003, 'claire.dubois@lumiere.fr',  'EU',   'Vector Storage Pro',  120.50,  'shipped',        0.04, timestamp '2026-12-01 11:05:00'),
  (1004, 'kenji.sato@mirai.jp',       'APAC', 'GPU Inference Node', 2310.00,  'delivered',      0.19, timestamp '2026-12-01 13:40:00'),
  (1005, 'liam.oconnor@southern.au',  'AU',   'Edge Sensor Kit',     640.00,  'processing',     0.06, timestamp '2026-12-02 01:12:00'),
  (1006, 'elena.rossi@vento.it',      'EU',   'AI Compute Credits',  980.00,  'flagged_review', 0.87, timestamp '2026-12-02 08:30:00'),
  (1007, 'maya.patel@nimbus.io',      'US',   'GPU Inference Node', 3400.00,  'delivered',      0.11, timestamp '2026-12-02 15:50:00'),
  (1008, 'chloe.nguyen@pacific.au',   'AU',   'Vector Storage Pro',  295.00,  'shipped',        0.03, timestamp '2026-12-03 03:18:00');

-- 5. Create Table 2: High-volume Global Edge Telemetry (500 synthetic events for AI feature pipelines)
create table if not exists r2_lakehouse.sales.edge_events (
  event_id        bigint,
  user_email      varchar,
  region          varchar,
  edge_pop        varchar,
  event_type      varchar,
  latency_ms      integer,
  ai_intent_score double,
  event_ts        timestamp
);

insert into r2_lakehouse.sales.edge_events
select
  10000 + i as event_id,
  'user_' || i || '@' || case (i % 4)
    when 0 then 'eu-client.de'
    when 1 then 'us-client.com'
    when 2 then 'apac-client.sg'
    else 'au-client.com.au'
  end as user_email,
  case (i % 4)
    when 0 then 'EU'
    when 1 then 'US'
    when 2 then 'APAC'
    else 'AU'
  end as region,
  case (i % 4)
    when 0 then 'FRA'
    when 1 then 'IAD'
    when 2 then 'SIN'
    else 'SYD'
  end as edge_pop,
  case (i % 3)
    when 0 then 'inference_request'
    when 1 then 'checkout_click'
    else 'search_query'
  end as event_type,
  12 + ((i * 17) % 140) as latency_ms,
  round(((i * 37) % 100) / 100.0, 2) as ai_intent_score,
  timestamp '2026-12-01 00:00:00' + to_minutes(i * 5) as event_ts
from generate_series(1, 500) as t(i);
