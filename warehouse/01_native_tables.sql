-- L04 · The working set, loaded into native BigQuery tables (group 05)
-- Dataset: data-engineering-i1.g05_warehouse (europe-west1)
-- Source: the connector's road in bronze, through the external tables of
-- 00_bronze_airbyte_external.sql (ADR-0003).
-- Run with: bq query --use_legacy_sql=false < warehouse/01_native_tables.sql
--
-- Loaded as landed: duplicate copies from the connector stay (removed in
-- lesson 5), and _airbyte_extracted_at is kept so that lesson 5 can keep the
-- latest copy. Columns are listed by name: what the three queries in
-- docs/warehouse-tuning.md need, and nothing personal they do not need.
-- Money arrives as FLOAT from Airbyte and is cast to NUMERIC here.

-- orders: filtered by date in every question, so partitioned by order_date.
-- Clustered by buyer_id for the customer-history question.
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.orders`
PARTITION BY order_date
CLUSTER BY buyer_id
OPTIONS (description = "Orders from the connector's road, as landed (duplicates kept). Partitioned by order_date, clustered by buyer_id.")
AS
SELECT
  order_id,
  buyer_id,
  payment_id,
  discount_id,
  order_date,
  _airbyte_extracted_at
FROM `data-engineering-i1.g05_bronze.airbyte_orders`;

-- order_items: has no date of its own. order_date is copied in from orders at
-- load (every copy of an order has the same date), so the lines can be
-- partitioned the same way. Clustered by p_id for per-product questions.
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.order_items`
PARTITION BY order_date
CLUSTER BY p_id
OPTIONS (description = "Order lines from the connector's road, as landed (duplicates kept), with the order's order_date. Partitioned by order_date, clustered by p_id.")
AS
SELECT
  i.order_id,
  i.p_id,
  i.qty,
  CAST(i.price_at_purchase AS NUMERIC) AS price_at_purchase,
  o.order_date,
  i._airbyte_extracted_at
FROM `data-engineering-i1.g05_bronze.airbyte_order_items` AS i
JOIN (
  SELECT DISTINCT order_id, order_date
  FROM `data-engineering-i1.g05_bronze.airbyte_orders`
) AS o
  USING (order_id);

-- product: the connector copies the whole catalogue at every sync. Each copy
-- is a partition (synced_on), so "the current catalogue" is a filter on the
-- latest partition. p_desc is left out: no question reads it.
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.product`
PARTITION BY synced_on
CLUSTER BY p_id
OPTIONS (description = "Catalogue snapshots from the connector, one partition per sync day (synced_on). Clustered by p_id.")
AS
SELECT
  p_id,
  p_name,
  category_id,
  CAST(price AS NUMERIC) AS price,
  qty,
  DATE(_airbyte_extracted_at) AS synced_on,
  _airbyte_extracted_at
FROM `data-engineering-i1.g05_bronze.airbyte_product`;
