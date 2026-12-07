# 📊 Snowflake Data Metric Functions (DMFs): Implementation Plan & Conference Demo Script

This plan outlines a step-by-step roadmap to implement Snowflake's **Data Metric Functions (DMFs)** to continuously monitor data quality. It is structured as a **live, high-impact conference demo** using your `atlassian_jira` ingestion context.

---

## 🎭 The Demo Scenario: "Jira Ingestion Guardrails"
We will simulate a live ingestion pipeline where Jira issues are being loaded into `atlassian_jira.raw.issues`. We will show how to:
1. Attach standard and advanced system DMFs.
2. Group metrics using **`WITHIN GROUP`** (e.g. checking nulls per Jira project).
3. Set up **Referential Integrity** checks against a `users` table.
4. Establish **expectations and alerts** (the "Circuit Breaker").
5. Inject "bad data" and show Snowflake catching it, alerting us, and letting us drill down to the exact offending rows.

---

## 🛠️ Phase 1: Creating the Demo Environment (Preparation)
Run these statements to set up a clean, sandboxed playground schema and tables:

```sql
-- Run as sysadmin (the project deployment owner)
use role sysadmin;
use warehouse hopper;

-- 1. Create a dedicated analytics/reporting sandbox
create or alter schema atlassian_jira.analytics;

-- 2. Create the Users Reference Table
create or replace table atlassian_jira.analytics.users (
    user_id varchar primary key,
    display_name varchar
);

-- 3. Populate Reference Data
insert into atlassian_jira.analytics.users values 
  ('U_001', 'Alice Dev'),
  ('U_002', 'Bob Lead');

-- 4. Create the Ingestion Table we will monitor
create or replace table atlassian_jira.analytics.jira_issues (
    issue_id varchar primary key,
    project_key varchar,
    issue_status varchar,
    priority varchar,
    assignee_id varchar,
    created_at timestamp_ntz,
    resolved_at timestamp_ntz
);

-- 5. Insert initially "clean" data
insert into atlassian_jira.analytics.jira_issues values 
  ('JIRA-101', 'OLLO', 'Open', 'High', 'U_001', '2026-08-10 09:00:00'::timestamp_ntz, null),
  ('JIRA-102', 'OLLO', 'In Progress', 'Medium', 'U_002', '2026-08-10 10:00:00'::timestamp_ntz, null),
  ('JIRA-103', 'ATLAS', 'Resolved', 'Low', 'U_001', '2026-08-09 08:00:00'::timestamp_ntz, '2026-08-10 12:00:00'::timestamp_ntz);
```

---

## 🎤 The Live Demo: Step-by-Step Script

### Step 1: Attach Basic & Advanced System DMFs
*Explain to the audience that standard column statistics like uniqueness or null counts can be added without writing a single line of procedural check code.*

```sql
-- 1. Attach basic checks: null count and unique constraints
alter table atlassian_jira.analytics.jira_issues
  add data_metric_function snowflake.core.null_count on (issue_id),
  add data_metric_function snowflake.core.unique_count on (issue_id);

-- 2. Attach declarative value validations (ACCEPTED_VALUES)
-- Ensures issue status fits our workflow lifecycle and priority is specified
alter table atlassian_jira.analytics.jira_issues
  add data_metric_function snowflake.core.accepted_values on (
    issue_status, 
    issue_status -> issue_status in ('Open', 'In Progress', 'Resolved', 'Closed')
  ),
  add data_metric_function snowflake.core.accepted_values on (
    priority, 
    priority -> priority in ('High', 'Medium', 'Low')
  );
```

### Step 2: Establish Cross-Table Referential Integrity
*Showcase Snowflake's native ability to validate foreign keys without creating expensive `LEFT JOIN` views or dbt tests.*

```sql
-- Ensure that any assigned user actually exists in the core Users table
alter table atlassian_jira.analytics.jira_issues
  add data_metric_function snowflake.core.referential_integrity_count on (
    assignee_id, 
    table(atlassian_jira.analytics.users(user_id))
  )
  expectation zero_orphans (value = 0);
```

### Step 3: Segmented Quality Monitoring (`WITHIN GROUP`)
*Highlight the `WITHIN GROUP` clause. Demonstrates tracking nulls separately for each project (e.g. OLLO vs. ATLAS) to find which ingestion streams are failing.*

```sql
-- Monitor null values in priority grouped by project
alter table atlassian_jira.analytics.jira_issues
  add data_metric_function snowflake.core.null_count on (priority)
    within group (project_key);
```

### Step 4: Write a Custom Cross-Column DMF
*Create a custom business-logic check verifying that tickets cannot be resolved before they are created.*

```sql
-- Create a custom DMF to validate date progression
create or replace data metric function atlassian_jira.analytics.date_progression_check(
  issue_table table(
    created_at timestamp_ntz,
    resolved_at timestamp_ntz
  )
)
returns number
as
$$
  select count(*) 
  from issue_table 
  where resolved_at is not null and resolved_at < created_at
$$;

-- Attach our custom function to the issues table
alter table atlassian_jira.analytics.jira_issues
  add data_metric_function atlassian_jira.analytics.date_progression_check on (created_at, resolved_at)
  expectation chronological_dates (value = 0);
```

### Step 5: Configure schedules and verify attachments
*Show the audience how Snowflake lists these configurations under the hood.*

```sql
-- Set the schema evaluation schedule to run when data changes
alter schema atlassian_jira.analytics 
  set data_metric_schedule = 'TRIGGER_ON_CHANGES';

-- Verify the active DMF configurations
select 
    ref_entity_name, 
    metric_name, 
    schedule,
    level
from table(information_schema.data_metric_function_references(
    ref_entity_name => 'atlassian_jira.analytics.jira_issues',
    ref_entity_domain => 'table'
));
```

### Step 6: Inject "Bad Data" (The Ingestion Failure)
*Simulate an ingestion bug: load an issue with an invalid status (`'QA_TEST'`), an orphaned user id (`'U_999'`), and a timeline violation (resolved in the past).*

```sql
-- Insert a toxic record breaking multiple quality gates
insert into atlassian_jira.analytics.jira_issues values 
  ('JIRA-999', 'OLLO', 'QA_TEST', 'High', 'U_999', '2026-08-10 14:00:00'::timestamp_ntz, '2026-08-01 12:00:00'::timestamp_ntz);
```

### Step 7: Run Evaluation & Query Results
*Run the quality scan manually (instead of waiting for the scheduler) and display the metrics dashboard.*

```sql
-- Force manual evaluation of expectations
select system$evaluate_data_quality_expectations(
    'atlassian_jira.analytics.jira_issues', 
    'table'
);

-- Retrieve the expectation check status (Pass/Fail)
select 
    expectation_name,
    expectation_expression,
    value as violation_count,
    expectation_violated,
    measurement_time
from snowflake.local.data_quality_monitoring_expectation_status
where table_schema = 'ANALYTICS'
order by measurement_time desc;

-- Query the raw values for all metrics including WITHIN GROUP breakdowns
select 
    metric_name,
    value as metric_value,
    argument_names[0]::varchar as column_monitored,
    group_by_info,
    measurement_time
from table(snowflake.local.data_quality_monitoring_results(
    ref_entity_name => 'atlassian_jira.analytics.jira_issues',
    ref_entity_domain => 'table'
))
order by measurement_time desc;
```

### Step 8: Drill Down to Offending Rows
*The climax of the demo: using `SYSTEM$DATA_METRIC_SCAN` to extract the exact toxic rows that triggered the referential integrity failure.*

```sql
-- Fetch the exact rows causing referential integrity violations
select *
from table(system$data_metric_scan(
    ref_entity_name  => 'atlassian_jira.analytics.jira_issues',
    metric_name      => 'snowflake.core.referential_integrity_count',
    argument_name    => 'ASSIGNEE_ID'
));
```

---

## 📈 Phase 2: Schema Health & SLA Alerting (Operationalizing)

To scale this to production, you can deploy a **Circuit Breaker** alert that fires when overall schema health falls below **95%**:

```sql
-- Create an SLA Alert
create or replace alert atlassian_jira.analytics.schema_sla_alert
  warehouse = hopper
  schedule = '15 MINUTE'
if (exists (
  with table_list as (
    SELECT table_name
    FROM atlassian_jira.information_schema.tables
    WHERE table_catalog = 'ATLASSIAN_JIRA'
      AND table_schema = 'ANALYTICS'
      AND table_type = 'BASE TABLE'
  ),
  all_metrics as (
    SELECT t.table_name, r.value
    FROM table_list t,
    lateral (
      SELECT *
      FROM table(snowflake.local.data_quality_monitoring_results(
        ref_entity_name => 'atlassian_jira.analytics.' || t.table_name,
        ref_entity_domain => 'table'
      ))
      qualify row_number() over (partition by metric_name, argument_ids order by measurement_time desc) = 1
    ) r
  ),
  health_check as (
    -- Calculate health score (0 violations = healthy)
    SELECT round((count_if(value = 0) * 100.0) / nullif(count(*), 0), 1) as health_pct
    FROM all_metrics
  )
  select 1 from health_check where health_pct < 95
))
then call sysadmin.send_notification('Atlassian Jira Schema Health SLA violated! Pipeline halted.');
```
