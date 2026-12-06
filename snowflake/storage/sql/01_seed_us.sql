-- ============================================================================
-- 01_seed_us.sql
-- Regional edge writer (United States) writing Iceberg tables to R2
-- Target bucket / catalog: us-demo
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

create schema if not exists r2_cat.sales;

drop table if exists r2_cat.sales.orders;
create table r2_cat.sales.orders (
  order_id varchar,
  region varchar,
  customer_email varchar,
  order_total_aud double,
  status varchar,
  created_at timestamp
);

insert into r2_cat.sales.orders values
  ('ORD-US-2001', 'US', 'alex.rivera@example.com', 215.75, 'COMPLETED', timestamp '2026-11-28 14:10:00'),
  ('ORD-US-2002', 'US', 'jordan.lee@example.com', 540.00, 'COMPLETED', timestamp '2026-11-28 19:30:00'),
  ('ORD-US-2003', 'US', 'priya.nair@example.com', 98.40, 'SHIPPED', timestamp '2026-11-29 01:12:00');

drop table if exists r2_cat.sales.edge_events;
create table r2_cat.sales.edge_events (
  event_id bigint,
  region varchar,
  device_id varchar,
  event_type varchar,
  latency_ms integer,
  payload varchar,
  recorded_at timestamp
);

insert into r2_cat.sales.edge_events
select
  1000 + i as event_id,
  'US' as region,
  'pos-iad-' || lpad(((i % 12) + 1)::varchar, 2, '0') as device_id,
  case (i % 4)
    when 0 then 'CHECKOUT'
    when 1 then 'SCAN'
    when 2 then 'HEARTBEAT'
    else 'RECEIPT_PRINT'
  end as event_type,
  (14 + (i * 5) % 40)::integer as latency_ms,
  '{"pop":"IAD","store_cluster":"us-east"}' as payload,
  timestamp '2026-11-29 00:00:00' + to_minutes(i) as recorded_at
from range(1, 201) t(i);

select region, count(*) as order_count, round(sum(order_total_aud), 2) as total_aud
from r2_cat.sales.orders
group by region;

select region, count(*) as event_count, round(avg(latency_ms), 1) as avg_latency_ms
from r2_cat.sales.edge_events
group by region;
