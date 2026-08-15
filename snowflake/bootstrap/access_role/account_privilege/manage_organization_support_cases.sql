use role accountadmin;

create or alter role manage_organization_support_cases;
grant role manage_organization_support_cases to role privilege_admin;
grant ownership on role manage_organization_support_cases to role privilege_admin copy current grants;

use role orgadmin;
grant manage organization support cases on account to role manage_organization_support_cases;
