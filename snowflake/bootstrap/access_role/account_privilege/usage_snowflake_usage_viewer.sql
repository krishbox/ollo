use role accountadmin;

create or alter role usage_snowflake_usage_viewer;
grant role usage_snowflake_usage_viewer to role privilege_admin;
grant ownership on role usage_snowflake_usage_viewer to role privilege_admin copy current grants;

grant database role snowflake.usage_viewer to role usage_snowflake_usage_viewer;
