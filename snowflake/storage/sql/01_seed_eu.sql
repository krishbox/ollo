-- ============================================================================
-- 01_seed_eu.sql
-- Regional edge writer (Europe) writing Iceberg tables to R2
-- Target bucket / catalog: eu-demo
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
  ('ORD-EU-3001', 'EU', 'lukas.muller@example.de', 410.20, 'COMPLETED', timestamp '2026-11-28 08:05:00'),
  ('ORD-EU-3002', 'EU', 'claire.dubois@example.fr', 175.00, 'COMPLETED', timestamp '2026-11-28 16:45:00'),
  ('ORD-EU-3003', 'EU', 'elena.rossi@example.it', 289.50, 'PROCESSING', timestamp '2026-11-29 05:50:00');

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
  2000 + i as event_id,
  'EU' as region,
  'pos-fra-' || lpad(((i % 12) + 1)::varchar, 2, '0') as device_id,
  case (i % 4)
    when 0 then 'CHECKOUT'
    when 1 then 'SCAN'
    when 2 then 'HEARTBEAT'
    else 'RECEIPT_PRINT'
  end as event_type,
  (11 + (i * 9) % 38)::integer as latency_ms,
  '{"pop":"FRA","store_cluster":"eu-west"}' as payload,
  timestamp '2026-11-29 00:00:00' + to_minutes(i) as recorded_at
from range(1, 201) t(i);

select region, count(*) as order_count, round(sum(order_total_aud), 2) as total_aud
from r2_cat.sales.orders
group by region;

select region, count(*) as event_count, round(avg(latency_ms), 1) as avg_latency_ms
from r2_cat.sales.edge_events
group by region;
