# Runbook: GDPR Article 17 Erasure (Right-to-be-Forgotten)

## Objective
Execute a legally compliant right-to-be-forgotten request for a target user (`customer_id` or `buyer_id`) across all storage tiers within 30 days of receipt, while preserving historical aggregate financial reporting integrity.

---

## Pre-flight Checklist
- [ ] Validated identity of data subject via data protection officer (DPO) confirmation ticket.
- [ ] Confirmed target identifier: `TARGET_CUSTOMER_ID` (Postgres / BigQuery) and `TARGET_BUYER_ID` (Clickstream).
- [ ] Acknowledged scope: 
  - GCS bronze landing bucket (`gs://<bucket_name>/`)
  - BigQuery staging tables (`raw_airbyte_*` and native datasets)
  - BigQuery gold / mart tables (`fct_order_items`, `fct_daily_demand`)
  - Redaction of free-text review entries.

---

## Step-by-Step Erasure Procedure

### 1. BigQuery Native Warehouse Tables (Deterministic Erasure)

Run the following parameterized DML statements in BigQuery console or via `bq query --use_legacy_sql=false`:

```sql
DECLARE target_id STRING DEFAULT 'TARGET_CUSTOMER_ID_HERE';

-- 1. Remove contact & shipping details
DELETE FROM `warehouse.shipping_details`
WHERE shipping_address_id IN (
    SELECT shipping_address_id 
    FROM `warehouse.customer_shipping` 
    WHERE customer_id = target_id
);

DELETE FROM `warehouse.customer_shipping`
WHERE customer_id = target_id;

-- 2. Anonymize Orders (Preserve aggregate financial and tax metrics without personal link)
UPDATE `warehouse.orders`
SET customer_id = 'DELETED_USER'
WHERE customer_id = target_id;

-- 3. Scrub Clickstream events
DELETE FROM `warehouse.clickstream`
WHERE buyer_id = target_id;

-- 4. Scrub any review text linked to the customer if tracked, or sanitize matching reviews
UPDATE `warehouse.reviews`
SET r_desc = '[REDACTED PURSUANT TO GDPR ART 17]'
WHERE review_id IN (
    -- If customer mapping is present in review lineage
    SELECT review_id FROM `warehouse.reviews` WHERE customer_id = target_id
);