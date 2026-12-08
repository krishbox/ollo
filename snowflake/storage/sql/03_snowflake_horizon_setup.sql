-- ============================================================================
-- 03_snowflake_horizon_setup.sql
-- Multi-region Cloudflare R2 + Snowflake Horizon Catalog setup
--
-- Architecture:
--   1. Three regional R2 buckets (au-demo, us-demo, eu-demo) + R2 Data Catalogs
--   2. Three S3COMPAT External Volumes + Three ICEBERG_REST Catalog Integrations
--   3. Three Catalog-Linked Databases (au_edge_lakehouse, us_edge_lakehouse, eu_edge_lakehouse)
--   4. Base-table Row Access & Dynamic PII Masking policies (cascade to all readers)
--   5. Unified global_edge_lakehouse.sales.orders SECURE VIEW (UNION ALL)
-- ============================================================================

use role accountadmin;

-- Drop existing catalog-linked databases first so external volumes and catalog
-- integrations can be replaced cleanly on re-runs.
drop database if exists au_edge_lakehouse;
drop database if exists us_edge_lakehouse;
drop database if exists eu_edge_lakehouse;

-- ----------------------------------------------------------------------------
-- 1. Regional External Volumes (S3-compatible API to Cloudflare R2, $0 egress)
-- ----------------------------------------------------------------------------

create or replace external volume r2_au_vol
  storage_locations = (
    (
      name = 'r2-au-demo'
      storage_provider = 'S3COMPAT'
      storage_base_url = 's3compat://au-demo/'
      storage_endpoint = 'a540d11d310556469a3a7133f354f741.r2.cloudflarestorage.com'
      credentials = (
        aws_key_id = '<r2_s3_access_key_id>'
        aws_secret_key = '<r2_s3_secret_access_key>'
      )
    )
  )
  allow_writes = false;

create or replace external volume r2_us_vol
  storage_locations = (
    (
      name = 'r2-us-demo'
      storage_provider = 'S3COMPAT'
      storage_base_url = 's3compat://us-demo/'
      storage_endpoint = 'a540d11d310556469a3a7133f354f741.r2.cloudflarestorage.com'
      credentials = (
        aws_key_id = '<r2_s3_access_key_id>'
        aws_secret_key = '<r2_s3_secret_access_key>'
      )
    )
  )
  allow_writes = false;

create or replace external volume r2_eu_vol
  storage_locations = (
    (
      name = 'r2-eu-demo'
      storage_provider = 'S3COMPAT'
      storage_base_url = 's3compat://eu-demo/'
      storage_endpoint = 'a540d11d310556469a3a7133f354f741.r2.cloudflarestorage.com'
      credentials = (
        aws_key_id = '<r2_s3_access_key_id>'
        aws_secret_key = '<r2_s3_secret_access_key>'
      )
    )
  )
  allow_writes = false;

-- ----------------------------------------------------------------------------
-- 2. Regional Iceberg REST Catalog Integrations (R2 Data Catalog)
-- ----------------------------------------------------------------------------

create or replace catalog integration r2_au_catalog_int
  catalog_source = iceberg_rest
  table_format = iceberg
  catalog_namespace = 'sales'
  rest_config = (
    catalog_uri = 'https://catalog.cloudflarestorage.com/a540d11d310556469a3a7133f354f741/au-demo'
    warehouse = 'a540d11d310556469a3a7133f354f741_au-demo'
  )
  rest_authentication = (
    type = bearer
    bearer_token = '<r2_catalog_api_token>'
  )
  enabled = true;

create or replace catalog integration r2_us_catalog_int
  catalog_source = iceberg_rest
  table_format = iceberg
  catalog_namespace = 'sales'
  rest_config = (
    catalog_uri = 'https://catalog.cloudflarestorage.com/a540d11d310556469a3a7133f354f741/us-demo'
    warehouse = 'a540d11d310556469a3a7133f354f741_us-demo'
  )
  rest_authentication = (
    type = bearer
    bearer_token = '<r2_catalog_api_token>'
  )
  enabled = true;

create or replace catalog integration r2_eu_catalog_int
  catalog_source = iceberg_rest
  table_format = iceberg
  catalog_namespace = 'sales'
  rest_config = (
    catalog_uri = 'https://catalog.cloudflarestorage.com/a540d11d310556469a3a7133f354f741/eu-demo'
    warehouse = 'a540d11d310556469a3a7133f354f741_eu-demo'
  )
  rest_authentication = (
    type = bearer
    bearer_token = '<r2_catalog_api_token>'
  )
  enabled = true;

-- ----------------------------------------------------------------------------
-- 3. Regional Catalog-Linked Databases (auto-synced from R2 Data Catalogs)
-- ----------------------------------------------------------------------------

create or replace database au_edge_lakehouse
  linked_catalog = (
    catalog = 'r2_au_catalog_int'
  )
  external_volume = 'r2_au_vol'
  catalog_case_sensitivity = case_insensitive;

create or replace database us_edge_lakehouse
  linked_catalog = (
    catalog = 'r2_us_catalog_int'
  )
  external_volume = 'r2_us_vol'
  catalog_case_sensitivity = case_insensitive;

create or replace database eu_edge_lakehouse
  linked_catalog = (
    catalog = 'r2_eu_catalog_int'
  )
  external_volume = 'r2_eu_vol'
  catalog_case_sensitivity = case_insensitive;

-- ----------------------------------------------------------------------------
-- 4. Global Governance Policies (attached directly to regional Iceberg tables)
-- ----------------------------------------------------------------------------

create database if not exists global_edge_lakehouse;
create schema if not exists global_edge_lakehouse.sales;

create or replace row access policy global_edge_lakehouse.sales.regional_isolation_policy
as (row_region varchar) returns boolean ->
  case
    when current_role() in ('ACCOUNTADMIN', 'GLOBAL_EXEC', 'PII_ADMIN') then true
    when current_role() = 'AU_ANALYST' and row_region = 'AU' then true
    when current_role() = 'US_ANALYST' and row_region = 'US' then true
    when current_role() = 'EU_ANALYST' and row_region = 'EU' then true
    else false
  end;

create or replace masking policy global_edge_lakehouse.sales.email_pii_mask
as (val varchar) returns varchar ->
  case
    when current_role() in ('ACCOUNTADMIN', 'PII_ADMIN') then val
    else '***@***'
  end;

-- Attach policies directly to base Iceberg tables so they cascade to views & IRC clients
alter iceberg table au_edge_lakehouse.sales.orders
  add row access policy global_edge_lakehouse.sales.regional_isolation_policy on (region);
alter iceberg table au_edge_lakehouse.sales.orders
  modify column customer_email set masking policy global_edge_lakehouse.sales.email_pii_mask;

alter iceberg table us_edge_lakehouse.sales.orders
  add row access policy global_edge_lakehouse.sales.regional_isolation_policy on (region);
alter iceberg table us_edge_lakehouse.sales.orders
  modify column customer_email set masking policy global_edge_lakehouse.sales.email_pii_mask;

alter iceberg table eu_edge_lakehouse.sales.orders
  add row access policy global_edge_lakehouse.sales.regional_isolation_policy on (region);
alter iceberg table eu_edge_lakehouse.sales.orders
  modify column customer_email set masking policy global_edge_lakehouse.sales.email_pii_mask;

-- ----------------------------------------------------------------------------
-- 5. Unified Global Secure Views (policies cascade from regional base tables)
-- ----------------------------------------------------------------------------

create or replace secure view global_edge_lakehouse.sales.orders as
select order_id, region, customer_email, order_total_aud, status, created_at
from au_edge_lakehouse.sales.orders
union all
select order_id, region, customer_email, order_total_aud, status, created_at
from us_edge_lakehouse.sales.orders
union all
select order_id, region, customer_email, order_total_aud, status, created_at
from eu_edge_lakehouse.sales.orders;

create or replace secure view global_edge_lakehouse.sales.edge_events as
select event_id, region, device_id, event_type, latency_ms, payload, recorded_at
from au_edge_lakehouse.sales.edge_events
union all
select event_id, region, device_id, event_type, latency_ms, payload, recorded_at
from us_edge_lakehouse.sales.edge_events
union all
select event_id, region, device_id, event_type, latency_ms, payload, recorded_at
from eu_edge_lakehouse.sales.edge_events;

-- ----------------------------------------------------------------------------
-- 6. Verification Queries
-- ----------------------------------------------------------------------------

select region, count(*) as order_count, round(sum(order_total_aud), 2) as total_aud
from global_edge_lakehouse.sales.orders
group by region
order by region;

select region, count(*) as event_count, round(avg(latency_ms), 1) as avg_latency_ms
from global_edge_lakehouse.sales.edge_events
group by region
order by region;
