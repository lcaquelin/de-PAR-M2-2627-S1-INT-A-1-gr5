-- L04 · "Before" versions of the native tables, for docs/warehouse-tuning.md
-- Each variant removes one change from the final tables of
-- 01_native_tables.sql, so that every change is measured on its own.
-- Same rows and columns as the final tables; only the layout differs.
-- Kept until the lesson 4 review is merged, so that the reviewer can re-run
-- the measurements; then dropped with the statements at the end of this file.

-- No partitioning, no clustering.
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.tuning_orders_flat` AS
SELECT order_id, buyer_id, payment_id, discount_id, order_date, _airbyte_extracted_at
FROM `data-engineering-i1.g05_warehouse.orders`;

-- Partitioned by month instead of day, no clustering.
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.tuning_orders_by_month`
PARTITION BY DATE_TRUNC(order_date, MONTH) AS
SELECT order_id, buyer_id, payment_id, discount_id, order_date, _airbyte_extracted_at
FROM `data-engineering-i1.g05_warehouse.orders`;

-- Partitioned by day, not clustered.
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.tuning_orders_by_day`
PARTITION BY order_date AS
SELECT order_id, buyer_id, payment_id, discount_id, order_date, _airbyte_extracted_at
FROM `data-engineering-i1.g05_warehouse.orders`;

CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.tuning_order_items_flat` AS
SELECT order_id, p_id, qty, price_at_purchase, order_date, _airbyte_extracted_at
FROM `data-engineering-i1.g05_warehouse.order_items`;

CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.tuning_order_items_by_day`
PARTITION BY order_date AS
SELECT order_id, p_id, qty, price_at_purchase, order_date, _airbyte_extracted_at
FROM `data-engineering-i1.g05_warehouse.order_items`;

CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.tuning_product_flat` AS
SELECT p_id, p_name, category_id, price, qty, synced_on, _airbyte_extracted_at
FROM `data-engineering-i1.g05_warehouse.product`;

CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.tuning_product_by_sync` 
PARTITION BY synced_on AS
SELECT p_id, p_name, category_id, price, qty, synced_on, _airbyte_extracted_at
FROM `data-engineering-i1.g05_warehouse.product`;

-- Clustered but not partitioned: is clustering held back by the small daily
-- partitions, or by the table's size?
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.tuning_orders_clustered_only`
CLUSTER BY buyer_id AS
SELECT order_id, buyer_id, payment_id, discount_id, order_date, _airbyte_extracted_at
FROM `data-engineering-i1.g05_warehouse.orders`;

CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.tuning_order_items_clustered_only`
CLUSTER BY p_id AS
SELECT order_id, p_id, qty, price_at_purchase, order_date, _airbyte_extracted_at
FROM `data-engineering-i1.g05_warehouse.order_items`;

-- After the review, drop the variants (run separately, not with the rest):
-- DROP TABLE `data-engineering-i1.g05_warehouse.tuning_orders_flat`;
-- DROP TABLE `data-engineering-i1.g05_warehouse.tuning_orders_by_month`;
-- DROP TABLE `data-engineering-i1.g05_warehouse.tuning_orders_by_day`;
-- DROP TABLE `data-engineering-i1.g05_warehouse.tuning_orders_clustered_only`;
-- DROP TABLE `data-engineering-i1.g05_warehouse.tuning_order_items_flat`;
-- DROP TABLE `data-engineering-i1.g05_warehouse.tuning_order_items_by_day`;
-- DROP TABLE `data-engineering-i1.g05_warehouse.tuning_order_items_clustered_only`;
-- DROP TABLE `data-engineering-i1.g05_warehouse.tuning_product_flat`;
-- DROP TABLE `data-engineering-i1.g05_warehouse.tuning_product_by_sync`;
