-- L04 · Daily Demand Materialized View (Group 05)
-- Target dataset: `data-engineering-i1.g05_warehouse`
-- Aggregates daily demand per product as specified in Deliverable 3.
-- Note: Uses CREATE OR REPLACE so re-running does not break when base tables are recreated.
-- BigQuery Materialized Views do not allow COUNT(DISTINCT); metrics rely on COUNT and SUM.

CREATE OR REPLACE MATERIALIZED VIEW `data-engineering-i1.g05_warehouse.mv_daily_product_demand`
PARTITION BY order_date
CLUSTER BY p_id
OPTIONS (
  enable_refresh = true,
  refresh_interval_minutes = 60,
  description = "Materialized view pre-aggregating daily product quantity and revenue"
) AS
SELECT
  o.order_date,
  oi.p_id,
  COUNT(1) AS order_lines_count,
  SUM(oi.qty) AS total_units_sold,
  SUM(oi.price_at_purchase * oi.qty) AS total_revenue
FROM
  `data-engineering-i1.g05_warehouse.orders` AS o
JOIN
  `data-engineering-i1.g05_warehouse.order_items` AS oi
  ON o.order_id = oi.order_id
GROUP BY
  o.order_date,
  oi.p_id;