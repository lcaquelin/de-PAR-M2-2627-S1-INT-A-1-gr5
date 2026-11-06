# Runbook: Investigating Slow Queries in the Warehouse

## Symptoms
- Query execution duration exceeds SLA (>30 seconds).
- High bytes billed or slow execution reported in BigQuery Query History.

## Diagnosis Steps
1. **Inspect Query History**: Open the Job ID in BigQuery console and check **Execution Details**.
2. **Verify Partition Pruning**: Check if `WHERE` filters on `order_purchase_timestamp` are active and not wrapped in functions that prevent pruning.
3. **Inspect Clustering**: Verify query filters use cluster keys like `order_status`.
4. **Check Joins**: Ensure joins are on unique keys and not producing unintentional Cartesian products.

## Remediation Steps
1. Add strict partition date bounds (`WHERE DATE(order_purchase_timestamp) BETWEEN ...`).
2. Select only needed columns instead of `SELECT *`.
3. Use the materialized view (`warehouse/02_materialized_view.sql`) for repetitive daily aggregations.