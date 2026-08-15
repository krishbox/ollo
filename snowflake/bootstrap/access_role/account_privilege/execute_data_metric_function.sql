use role accountadmin;

create or alter role execute_data_metric_function;
grant role execute_data_metric_function to role privilege_admin;
grant ownership on role execute_data_metric_function to role privilege_admin copy current grants;

grant execute data metric function on account to role execute_data_metric_function;
