use role accountadmin;

create or alter role manage_account_support_cases;
grant role manage_account_support_cases to role privilege_admin;
grant ownership on role manage_account_support_cases to role privilege_admin copy current grants;

grant manage account support cases on account to role manage_account_support_cases;
