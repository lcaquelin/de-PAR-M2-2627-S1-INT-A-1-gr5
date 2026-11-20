# Acceptance Criteria

This document maps our warehouse business acceptance criteria to executable dbt data quality tests, and explicitly lists criteria that cannot be checked automatically.

## Executable Acceptance Criteria (Automated Tests)

| Business Criterion | Verification Mechanism | dbt Test Name | Location |
| :--- | :--- | :--- | :--- |
| **Revenue is not double-counted** (Order item uniqueness) | Composite grain uniqueness check | `dbt_utils_unique_combination_of_columns_fct_order_items_order_id__product_id` | `models/marts/schema.yml` |
| **Demand aggregation grain is unique** | Composite grain uniqueness check on (product_id, country, order_date) | `dbt_utils_unique_combination_of_columns_fct_daily_demand_product_id__country__order_date` | `models/marts/schema.yml` |
| **Every sold item exists in catalog** | Referential integrity foreign key check | `relationships_fct_order_items_product_id__product_id__ref_dim_product_` | `models/marts/schema.yml` |
| **Every order date exists in calendar** | Referential integrity foreign key check | `relationships_fct_daily_demand_order_date__date_day__ref_dim_date_` | `models/marts/schema.yml` |
| **Product dimensions are unique & valid** | Uniqueness & Not-Null constraints | `unique_dim_product_product_id`, `not_null_dim_product_product_id` | `models/marts/schema.yml` |
| **Primary keys are populated at staging** | Not-Null constraints across all staging models | `not_null_stg_orders_order_id`, `not_null_stg_customers_customer_id`, `not_null_stg_order_items_order_id`, `not_null_stg_products_product_id` | `models/staging/stg_models.yml` |

---

## Non-Executable Acceptance Criteria (Manual / Not Testable via dbt)

| Business Criterion | Status | Reason it Cannot Be Automatically Tested in dbt |
| :--- | :--- | :--- |
| **"Customer PII (passwords, credit card numbers, CVVs) must never land in warehouse"** | Excluded at Ingestion | Once data arrives in the warehouse, the test would be too late. This is enforced upstream at the connector / extraction layer (Bronze boundary). |
| **"Data freshness is guaranteed within SLA when source systems fail silently"** | Monitored via Freshness Warnings | `dbt source freshness` can detect when timestamps are old, but it cannot differentiate between an upstream pipeline outage vs. a genuine business period with zero transactions (e.g. holiday lull) without an external heartbeat ping. |
| **"Review comments must not leak sensitive information"** | Unclassified / Free-Text | Free-text unstructured columns (`r_desc`) cannot be reliably validated using SQL assertion tests without NLP or dedicated DLP classification scanners. |