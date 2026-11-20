-- L04 · Daily demand, materialised (group 05)
-- Grain: one row per product per day, (p_id, order_date): the grain the ML
-- team asked for (docs/model/star-daily-demand.md, without country, which
-- stays external until lesson 5).
-- Reads one table: order_items carries order_date since 01_native_tables.sql,
-- so the view needs no join and BigQuery can refresh it incrementally.
-- Re-run this file after 01_native_tables.sql: replacing a base table
-- invalidates the views built on it.
-- The collapse ratio that decides whether it earns its place is in
-- docs/warehouse-tuning.md.

CREATE OR REPLACE MATERIALIZED VIEW `data-engineering-i1.g05_warehouse.mv_daily_demand`
PARTITION BY order_date
CLUSTER BY p_id
OPTIONS (
  enable_refresh = true,
  refresh_interval_minutes = 1440,  -- once a day: bronze is fed once a day (ADR-0003)
  description = "Units, revenue and order lines per product per day, from order_items as landed (duplicates included until lesson 5)."
)
AS
SELECT
  order_date,
  p_id,
  SUM(qty) AS units_sold,
  SUM(qty * price_at_purchase) AS revenue_eur,
  COUNT(*) AS order_lines
FROM `data-engineering-i1.g05_warehouse.order_items`
GROUP BY order_date, p_id;
