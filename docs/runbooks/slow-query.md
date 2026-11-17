# Runbook: Diagnosing and Remedying Slow or Costly BigQuery Queries

## Objective
This runbook provides on-call data engineers and analysts with step-by-step diagnostic workflows to identify, troubleshoot, and fix slow or unexpectedly expensive BigQuery queries against the Albert's Marketplace warehouse (`g05_warehouse`).

---

## 1. Initial Diagnostic Procedure
When alerted about a slow or high-cost query:

1. Open the [Google Cloud BigQuery Console](https://console.cloud.google.com/bigquery).
2. In the bottom panel, click **Project History** (or **Personal History**).
3. Locate the offending query by Job ID or start time and click on it.
4. Click the **Execution Details** tab.
5. Inspect the following three primary indicators:
   - **Elapsed time vs. Slot time**: High slot time with low elapsed time indicates healthy parallel processing. High elapsed time with low slot time indicates waiting/skew/I/O bottlenecks.
   - **Bytes processed vs. Bytes billed**: Confirms whether partitions were pruned or if a full scan occurred.
   - **Execution Graph**: Highlights which stage (Input, Join, Aggregate, Output) took the longest duration or produced data spills.

---

## 2. Six Diagnostic Cases and Actions

### Case 1: Query Result Cached vs. Uncached Performance
- **Console Click**: Check **Job Information** > **Result reuse**.
- **Evidence**: If it says "Cached", bytes processed is 0 B and execution is under 100 ms. If cache is invalid, execution time jumps to normal scan latency.
- **Rule out**: Ensure performance benchmarking is performed with **Enable cached results unchecked** in Query Settings.
- **Action**: Explain to reporting users that cache is invalidated whenever underlying tables change. Do not rely on cache for SLA guarantees.

### Case 2: Partition Pruning Failure (Full Table Scan)
- **Console Click**: Check **Job Information** > **Bytes processed**.
- **Evidence**: Query against `orders` reads ~4.8 MB instead of ~200 KB for a single-day query.
- **Rule out**: Look at the `WHERE` clause. Pruning fails if:
  - No filter on `order_date` is provided.
  - A function is wrapped around the partition column (e.g., `EXTRACT(YEAR FROM order_date) = 2023` prevents BigQuery pruning).
- **Action**: Rewrite filter to use direct date literals: `WHERE order_date BETWEEN '2023-01-01' AND '2023-01-31'`.

### Case 3: Ineffective Cluster Pruning
- **Console Click**: Check **Execution Details** > Stage 1 Input Records.
- **Evidence**: Stage input records equal total table records despite having a filter on product or buyer.
- **Rule out**: Check if the filter predicate uses the cluster keys (`p_id`, `buyer_id`) in order. If filters only touch non-clustered attributes (e.g., `price_at_purchase`), clustering provides 0 pruning.
- **Action**: Add primary cluster keys to filter predicates or join conditions.

### Case 4: Cartesian Product or Unbalanced Join
- **Console Click**: Open **Execution Graph** and select the `JOIN` stage.
- **Evidence**: Output rows from the stage are exponentially higher than input rows (e.g., inputs are 10,000 rows, but output is 5,000,000 rows).
- **Rule out**: Missing or duplicate join keys between `orders` and `order_items`.
- **Action**: Ensure joins match on primary keys (`ON o.order_id = oi.order_id`).

### Case 5: Slot Starvation / Resource Contention
- **Console Click**: Execution Details > **Slot Execution** chart.
- **Evidence**: High **Wait time** (yellow/orange bar) while **Compute time** is tiny.
- **Rule out**: Check concurrent jobs in Project History.
- **Action**: Stagger scheduled ELT queries and dbt runs away from interactive peak usage hours.

### Case 6: Excessive Column Projection (`SELECT *`)
- **Console Click**: In **Job Information**, check **Bytes processed**.
- **Evidence**: Query reads 5x to 10x more bytes than required for the analysis.
- **Rule out**: Inspect the query body for `SELECT *`.
- **Action**: Explicitly select only required analytical columns (`p_id`, `qty`, `order_date`). BigQuery charges per columnar bytes read.

---

## 3. Escalation Thresholds
Escalate to the Data Engineering Lead if:
1. A partitioned query continues to exceed **50 MB billed** despite applying partition and cluster bounds.
2. The query stage diagram shows persistent memory exhaustion (**Data spilled to disk**) on joins between primary keys.
3. Repetitive daily queries cannot be collapsed further; evaluate adding them to `warehouse/02_materialized_view.sql`.