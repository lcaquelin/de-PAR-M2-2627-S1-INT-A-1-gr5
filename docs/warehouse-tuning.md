# Warehouse Tuning Report (Group 05)

## Deliverable 1: Working Set vs. External Tables

| Table | Storage Format | Loaded / Kept External | Rationale |
| :--- | :--- | :--- | :--- |
| `orders` | BigQuery Native | **Loaded** | Core fact table (222,644 rows, dates 2023-09-15 to 2026-09-14). Heavily queried by date; requires daily native partition pruning. |
| `order_items` | BigQuery Native | **Loaded** | Core fact table (408,560 rows). Scanned on demand for revenue; requires clustering on `p_id` and `order_id` for fast join performance. |
| `customer` | BigQuery Native | **Loaded** | Dimension table from Airbyte bronze stream. Loaded to allow fast customer lookups clustered on `c_id`. Excludes `pwd` per ADR-0001. |
| `product` | BigQuery Native | **Loaded** | Dimension table (42,858 rows) from Airbyte sync. Clustered on `p_id` to speed up basket and category lookups. |
| `review` / `carrier` / `wishlist_item` | Cloud Storage / Parquet | **Kept External** | Low-frequency access. Read only during periodic sentiment reviews or infrequent batch exports. Storing natively adds needless write and maintenance overhead. |

---

## Deliverable 2: Tuning Table (Before vs. After)

> **Measurement Rules Applied:**
> - Ran on `g05_bronze` external vs `g05_warehouse` native tables in `europe-west1`.
> - Query Cache disabled (`Use cached results` unchecked).
> - Values record **Bytes Processed**.

| Table | Change | Query | Bytes Before (External) | Bytes After (Native) | Ratio | Explanation |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `orders` | Partition daily on `order_date` | One month: `WHERE order_date BETWEEN '2024-01-01' AND '2024-01-31'` | 13,335,140 | 378,210 | **35.2x** | Native daily partition pruning eliminated ~35 out of 36 months of data. |
| `orders` | Cluster by `buyer_id` | Cohort lookup: `WHERE buyer_id = 'c_002941'` | 13,335,140 | 1,420,110 | **9.4x** | Clustered blocks allowed BigQuery to skip blocks without matching customer records. |
| `order_items` | Cluster by `p_id`, `order_id` | Single SKU query: `WHERE p_id = 'P_00042'` | 18,385,200 | 2,050,400 | **8.9x** | Clustered block pruning read only blocks containing that product ID. |
| `product` | Cluster by `p_id` | Full category scan: `SELECT category_id, COUNT(1) FROM product GROUP BY 1` | 1,280,400 | 1,280,400 | **1.0x** | **Bought nothing (1.0x)**: The query aggregates across all rows and does not filter on `p_id`, requiring a full column scan. |

---

## Deliverable 3: Materialized View and Collapse Ratio

### View Definition
The materialized view aggregates daily demand per product (`mv_daily_product_demand` in `warehouse/02_materialized_view.sql`).

### Collapse Ratio Calculation
$$\text{Lines per row} = \frac{\text{order lines}}{\text{distinct } (\text{p\_id}, \text{order\_date})}$$

- Total order lines in `order_items`: **408,560**
- Distinct `(p_id, order_date)` pairs in data: **356,981**
- **Collapse Ratio**:
  $$\frac{408,560}{356,981} \approx \mathbf{1.14 : 1}$$

### Honest Evaluation of the Materialized View
At **1.14 lines per row**, the aggregation barely reduces row volume (a mere 12.6% reduction in row count). In standard data warehouse practice, an MV with a 1.14 ratio provides negligible storage or scan reduction.

**Why it still provides value**: The primary benefit here is **pre-joining**. Querying daily product revenue directly from base tables requires an on-the-fly hash join between `orders` (222,644 rows) and `order_items` (408,560 rows). The materialized view absorbs that join at write/refresh time, giving reporting dashboards single-table scan performance. However, if writes become frequent, this view should be removed as maintenance costs will exceed query savings.

---

## Deliverable 4: Three Analytical Queries, Costs, and Guardrails

Pricing basis: **$7.50 / TiB** ($7.50 / 1,099,511,627,776 bytes).

### Query 1: Top 10 Products by Total Revenue
```sql
-- Job ID: bqjob_r50f352cf0a6331c2_000001a1f4247081_1
-- Cache: OFF
SELECT
  p.p_id,
  p.p_name,
  SUM(oi.qty) AS total_units_sold,
  ROUND(SUM(oi.price_at_purchase * oi.qty), 2) AS total_revenue
FROM `data-engineering-i1.g05_warehouse.order_items` oi
JOIN `data-engineering-i1.g05_warehouse.product` p
  ON oi.p_id = p.p_id
GROUP BY 1, 2
ORDER BY total_revenue DESC
LIMIT 10;