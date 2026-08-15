use role accountadmin;

create or alter role usage_data_quality_monitoring_viewer;
grant role usage_data_quality_monitoring_viewer to role privilege_admin;
grant ownership on role usage_data_quality_monitoring_viewer to role privilege_admin copy current grants;

grant application role snowflake.data_quality_monitoring_viewer to role usage_data_quality_monitoring_viewer;
