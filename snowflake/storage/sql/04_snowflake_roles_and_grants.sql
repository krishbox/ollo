-- ============================================================================
-- 04_snowflake_roles_and_grants.sql
-- DDL only: creates regional & governance demo roles and grants least-privilege access
-- ============================================================================

use role accountadmin;
use warehouse compute_wh;

create role if not exists au_analyst;
create role if not exists us_analyst;
create role if not exists eu_analyst;
create role if not exists global_exec;
create role if not exists pii_admin;

grant role au_analyst to user krish;
grant role us_analyst to user krish;
grant role eu_analyst to user krish;
grant role global_exec to user krish;
grant role pii_admin to user krish;

grant usage on warehouse compute_wh to role au_analyst;
grant usage on warehouse compute_wh to role us_analyst;
grant usage on warehouse compute_wh to role eu_analyst;
grant usage on warehouse compute_wh to role global_exec;
grant usage on warehouse compute_wh to role pii_admin;

-- Grant access to the unified global Secure Views
grant usage on database global_edge_lakehouse to role au_analyst;
grant usage on database global_edge_lakehouse to role us_analyst;
grant usage on database global_edge_lakehouse to role eu_analyst;
grant usage on database global_edge_lakehouse to role global_exec;
grant usage on database global_edge_lakehouse to role pii_admin;

grant usage on schema global_edge_lakehouse.sales to role au_analyst;
grant usage on schema global_edge_lakehouse.sales to role us_analyst;
grant usage on schema global_edge_lakehouse.sales to role eu_analyst;
grant usage on schema global_edge_lakehouse.sales to role global_exec;
grant usage on schema global_edge_lakehouse.sales to role pii_admin;

grant select on all views in schema global_edge_lakehouse.sales to role au_analyst;
grant select on all views in schema global_edge_lakehouse.sales to role us_analyst;
grant select on all views in schema global_edge_lakehouse.sales to role eu_analyst;
grant select on all views in schema global_edge_lakehouse.sales to role global_exec;
grant select on all views in schema global_edge_lakehouse.sales to role pii_admin;

-- Grant access to regional Catalog-Linked Databases
grant usage on database au_edge_lakehouse to role au_analyst;
grant usage on database au_edge_lakehouse to role global_exec;
grant usage on database au_edge_lakehouse to role pii_admin;
grant usage on schema au_edge_lakehouse.sales to role au_analyst;
grant usage on schema au_edge_lakehouse.sales to role global_exec;
grant usage on schema au_edge_lakehouse.sales to role pii_admin;
grant select on all iceberg tables in schema au_edge_lakehouse.sales to role au_analyst;
grant select on all iceberg tables in schema au_edge_lakehouse.sales to role global_exec;
grant select on all iceberg tables in schema au_edge_lakehouse.sales to role pii_admin;

grant usage on database us_edge_lakehouse to role us_analyst;
grant usage on database us_edge_lakehouse to role global_exec;
grant usage on database us_edge_lakehouse to role pii_admin;
grant usage on schema us_edge_lakehouse.sales to role us_analyst;
grant usage on schema us_edge_lakehouse.sales to role global_exec;
grant usage on schema us_edge_lakehouse.sales to role pii_admin;
grant select on all iceberg tables in schema us_edge_lakehouse.sales to role us_analyst;
grant select on all iceberg tables in schema us_edge_lakehouse.sales to role global_exec;
grant select on all iceberg tables in schema us_edge_lakehouse.sales to role pii_admin;

grant usage on database eu_edge_lakehouse to role eu_analyst;
grant usage on database eu_edge_lakehouse to role global_exec;
grant usage on database eu_edge_lakehouse to role pii_admin;
grant usage on schema eu_edge_lakehouse.sales to role eu_analyst;
grant usage on schema eu_edge_lakehouse.sales to role global_exec;
grant usage on schema eu_edge_lakehouse.sales to role pii_admin;
grant select on all iceberg tables in schema eu_edge_lakehouse.sales to role eu_analyst;
grant select on all iceberg tables in schema eu_edge_lakehouse.sales to role global_exec;
grant select on all iceberg tables in schema eu_edge_lakehouse.sales to role pii_admin;
