-- L04 · The three questions this platform must answer, costed in
-- docs/warehouse-tuning.md. Every query filters on a partition column and
-- names its columns (never SELECT *).
-- Dates are literals on purpose: BigQuery prunes partitions only on a
-- filter it can evaluate before reading (a subquery such as MAX(order_date)
-- does not prune).

-- Q1 · Daily demand per product over a quarter: what the ML team's forecast
-- reads (docs/model/star-daily-demand.md).
SELECT order_date, p_id, SUM(qty) AS units_sold, SUM(qty * price_at_purchase) AS revenue_eur
FROM `data-engineering-i1.g05_warehouse.order_items`
WHERE order_date BETWEEN '2026-07-01' AND '2026-09-30'
GROUP BY order_date, p_id;

-- Q2 · Revenue per category per month for one year, priced against the
-- current catalogue (latest sync of product).
SELECT DATE_TRUNC(i.order_date, MONTH) AS month, p.category_id,
       SUM(i.qty) AS units_sold, SUM(i.qty * i.price_at_purchase) AS revenue_eur
FROM `data-engineering-i1.g05_warehouse.order_items` AS i
JOIN `data-engineering-i1.g05_warehouse.product` AS p
  ON p.p_id = i.p_id AND p.synced_on = '2026-11-19'
WHERE i.order_date BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY month, p.category_id;

-- Q3 · Top ten products by revenue over the last 30 days of orders.
SELECT p_id, SUM(qty) AS units_sold, SUM(qty * price_at_purchase) AS revenue_eur
FROM `data-engineering-i1.g05_warehouse.order_items`
WHERE order_date BETWEEN '2026-08-28' AND '2026-09-26'
GROUP BY p_id
ORDER BY revenue_eur DESC
LIMIT 10;
