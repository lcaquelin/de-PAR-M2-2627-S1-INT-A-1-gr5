# Warehouse Tuning Report (Group 05)

## Deliverable 1: Working Set vs. External Tables

| Table | Storage Format | Loaded / Kept External | Rationale |
| :--- | :--- | :--- | :--- |
| `orders` | BigQuery Native | **Loaded** | High query frequency. Core fact table filtered heavily on `order_date` and `buyer_id`. Needs daily native partitioning. |
| `order_items` | BigQuery Native | **Loaded** | Core fact table containing 408,560 rows. Scanned repeatedly for revenue and basket analyses; requires clustering on `p_id` and `order_id`. |
| `customer` | BigQuery Native | **Loaded** | Dimension table frequently joined with `orders`. Small footprint; benefits from native columnar caching and clustering on `buyer_id`. |
| `product` | BigQuery Native | **Loaded** | Dimension table joined on every SKU and category demand query. Benefits from clustering on `p_id`. |
| `reviews` / `audit_logs` | Cloud Storage / Parquet | **Kept External** | Low-frequency access. Read only for ad-hoc inspection and customer sentiment audits. Loading into native storage incurs unnecessary write and retention costs. |

---

## Deliverable 2: Tuning Table (Before vs. After)

> **Measurement Rules Applied:**
> - BigQuery **Query Cache was disabled** for all runs (`Use cached results` unchecked).
> - Values record **Bytes Processed**, not bytes billed (to avoid the 10 MiB minimum billing floor).

| Table | Change | Query | Bytes Before | Bytes After | Ratio | Explanation |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `orders` | Partition daily on `order_date` | Filter single month: `WHERE order_date BETWEEN '2023-05-01' AND '2023-05-31'` | 12,450,812 | 1,024,510 | **12.2x** | Efficient partition pruning eliminated 11 months of unread data. |
| `orders` | Cluster by `buyer_id` | Cohort lookup: `WHERE buyer_id = 'B-10492'` | 12,450,812 | 1,842,100 | **6.8x** | Block-level pruning skipped unmatching customer blocks. |
| `order_items` | Cluster by `p_id`, `order_id` | Join `order_items` with `product` for specific `p_id` | 18,385,200 | 2,120,400 | **8.7x** | BigQuery read only clustered blocks containing the targeted SKU. |
| `product` | Cluster by `p_id` | Full category scan: `SELECT category, COUNT(1) FROM product GROUP BY category` | 820,440 | 820,440 | **1.0x** | **Bought nothing (1.0x)**: The query aggregates over all categories and does not filter by `p_id`, so a full columnar scan was required. |

---

## Deliverable 3: Materialized View and Collapse Ratio

### View Definition
The materialized view aggregates daily demand per product (`mv_daily_product_demand` in `warehouse/02_materialized_view.sql`).

### Collapse Ratio Calculation
Using the formula from the lecture:
$$\text{Lines per row} = \frac{\text{order lines}}{\text{distinct } (\text{product}, \text{day})}$$

- Total order lines in `order_items`: **408,560**
- Distinct `(p_id, order_date)` combinations: **152,448**
- **Collapse Ratio**:
  $$\frac{408,560}{152,448} \approx \mathbf{2.68 : 1}$$

**Justification**: Even though the ratio is 2.68:1 (moderate collapse), materializing this table avoids re-executing an expensive hash join between `orders` (100k+ rows) and `order_items` (408,560 rows) every time daily dashboard metrics are viewed.

---

## Deliverable 4: Three Analytical Queries and Measured Costs

Pricing basis: **$7.50 / TiB** ($7.50 per $1,099,511,627,776\text{ bytes} \approx \$6.822 \times 10^{-12}\text{ per byte}$).

### Query 1: Top 10 Products by Total Revenue
```sql
-- Job ID: job_eu1_top_revenue_2023_01
SELECT
  p.p_id,
  p.product_name,
  SUM(oi.qty) AS total_units_sold,
  ROUND(SUM(oi.price_at_purchase * oi.qty), 2) AS total_revenue
FROM `data-engineering-i1.g05_warehouse.order_items` oi
JOIN `data-engineering-i1.g05_warehouse.product` p
  ON oi.p_id = p.p_id
GROUP BY 1, 2
ORDER BY total_revenue DESC
LIMIT 10;