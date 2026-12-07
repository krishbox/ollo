-- =====================================================================
-- database quality configuration for sample datasets
-- target: domain.sales.customer and domain.sales.orders
-- =====================================================================

use role sysadmin;
use warehouse hopper;

create database if not exists domain;
create schema if not exists sales with managed access;

create or replace table domain.sales.customer
as select * from snowflake_sample_data.tpch_sf1.customer;

create or replace table domain.sales.orders
as select * from snowflake_sample_data.tpch_sf1.orders;

-- ---------------------------------------------------------------------
-- 1. setup data quality schedule on the schema
-- ---------------------------------------------------------------------
alter schema domain.sales
  set data_metric_schedule = 'TRIGGER_ON_CHANGES';

-- ---------------------------------------------------------------------
-- 2. configure data quality for customer table
-- ---------------------------------------------------------------------

-- primary key constraints & null checks
alter table domain.sales.customer
  add data metric function snowflake.core.null_count on (c_custkey);

alter table domain.sales.customer
  add data metric function snowflake.core.unique_count on (c_custkey);

-- categorical values validation for market segment
alter table domain.sales.customer
  add data metric function snowflake.core.accepted_values on (
    c_mktsegment,
    c_mktsegment -> c_mktsegment in ('BUILDING', 'AUTOMOBILE', 'MACHINERY', 'HOUSEHOLD', 'FURNITURE')
  );

-- ---------------------------------------------------------------------
-- 3. configure data quality for orders table
-- ---------------------------------------------------------------------

-- primary key constraints & null checks
alter table domain.sales.orders
  add data metric function snowflake.core.null_count on (o_orderkey);

alter table domain.sales.orders
  add data metric function snowflake.core.unique_count on (o_orderkey);

-- enforce referential integrity (fk check)
alter table domain.sales.orders
  add data metric function snowflake.core.referential_integrity_count on (
    o_custkey,
    table(domain.sales.customer(c_custkey))
  )
  expectation valid_fk_customer (value = 0);

-- categorical values validation for order status
alter table domain.sales.orders
  add data metric function snowflake.core.accepted_values on (
    o_orderstatus,
    o_orderstatus -> o_orderstatus in ('O', 'F', 'P')
  )
  expectation valid_status (value = 0);

-- ---------------------------------------------------------------------
-- 4. verification and evaluation statements
-- ---------------------------------------------------------------------

-- check that dmfs are correctly registered on the tables
select *
from table(domain.information_schema.data_metric_function_references(
    ref_entity_name => 'domain.sales.customer',
    ref_entity_domain => 'table'
));

select *
from table(domain.information_schema.data_metric_function_references(
    ref_entity_name => 'domain.sales.orders',
    ref_entity_domain => 'table'
));

-- trigger manual evaluation to run the checks immediately
select system$evaluate_data_quality_expectations('domain.sales.orders', 'table');

-- query the results
select
    metric_name,
    value,
    argument_names[0]::varchar as column_name,
    measurement_time
from table(snowflake.local.data_quality_monitoring_results(
    ref_entity_name => 'domain.sales.orders',
    ref_entity_domain => 'table'
))
order by measurement_time desc;
