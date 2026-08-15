use role accountadmin;

create or alter role manage_user_support_cases;
grant role manage_user_support_cases to role privilege_admin;
grant ownership on role manage_user_support_cases to role privilege_admin copy current grants;

grant manage user support cases on account to role manage_user_support_cases;
