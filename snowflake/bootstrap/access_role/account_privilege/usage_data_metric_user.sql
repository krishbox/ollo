use role accountadmin;

create or alter role usage_data_metric_user;
grant role usage_data_metric_user to role privilege_admin;
grant ownership on role usage_data_metric_user to role privilege_admin copy current grants;

grant database role snowflake.data_metric_user to role usage_data_metric_user;
