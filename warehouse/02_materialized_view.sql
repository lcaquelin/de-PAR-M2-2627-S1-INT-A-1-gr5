-- L04 · Daily Revenue & Order Volume Materialized View (Group 05)
-- Pre-aggregates daily metrics for dashboard performance

CREATE MATERIALIZED VIEW IF NOT EXISTS `data-engineering-i1.g05_warehouse.mv_daily_sales_summary`
PARTITION BY purchase_date
CLUSTER BY order_status
OPTIONS (
  enable_refresh = true,
  refresh_interval_minutes = 60,
  description = "Materialized view pre-aggregating daily sales, order count, and freight value"
) AS
SELECT
  DATE(o.order_purchase_timestamp) AS purchase_date,
  o.order_status,
  COUNT(DISTINCT o.order_id) AS total_orders,
  SUM(oi.price) AS total_revenue,
  SUM(oi.freight_value) AS total_freight,
  COUNT(oi.order_item_id) AS total_items_sold
FROM
  `data-engineering-i1.g05_warehouse.orders` AS o
JOIN
  `data-engineering-i1.g05_warehouse.order_items` AS oi
  ON o.order_id = oi.order_id
GROUP BY
  purchase_date,
  order_status;