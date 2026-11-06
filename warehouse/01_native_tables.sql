-- L04 · Native BigQuery Tables for Albert's Marketplace (Group 05)
-- Target dataset: g05_warehouse (region: europe-west1)
-- Source: g05_bronze external/staging tables

-- 1. Customers Native Table
-- Clustered by state and customer_id for filtering & customer-level lookups
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.customers`
PARTITION BY DATE(_PARTITIONDATE)
CLUSTER BY customer_state, customer_id
OPTIONS (
  description = "Native customers warehouse table with clustering on state and ID",
  require_partition_filter = FALSE
) AS
SELECT
  customer_id,
  customer_unique_id,
  customer_zip_code_prefix,
  customer_city,
  customer_state
FROM
  `data-engineering-i1.g05_bronze.customers`;

-- 2. Orders Native Table
-- Partitioned daily on order_purchase_timestamp to speed up date-range queries
-- Clustered by order_status and customer_id
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.orders`
PARTITION BY DATE(order_purchase_timestamp)
CLUSTER BY order_status, customer_id
OPTIONS (
  description = "Native orders warehouse table partitioned by purchase date and clustered by status and customer",
  require_partition_filter = FALSE
) AS
SELECT
  order_id,
  customer_id,
  order_status,
  TIMESTAMP(order_purchase_timestamp) AS order_purchase_timestamp,
  TIMESTAMP(order_approved_at) AS order_approved_at,
  TIMESTAMP(order_delivered_carrier_date) AS order_delivered_carrier_date,
  TIMESTAMP(order_delivered_customer_date) AS order_delivered_customer_date,
  TIMESTAMP(order_estimated_delivery_date) AS order_estimated_delivery_date
FROM
  `data-engineering-i1.g05_bronze.orders`;

-- 3. Order Items Native Table
-- Partitioned on shipping_limit_date and clustered on product_id and seller_id
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.order_items`
PARTITION BY DATE(shipping_limit_date)
CLUSTER BY product_id, seller_id
OPTIONS (
  description = "Native order items warehouse table partitioned by shipping limit date and clustered by product and seller",
  require_partition_filter = FALSE
) AS
SELECT
  order_id,
  order_item_id,
  product_id,
  seller_id,
  TIMESTAMP(shipping_limit_date) AS shipping_limit_date,
  CAST(price AS NUMERIC) AS price,
  CAST(freight_value AS NUMERIC) AS freight_value
FROM
  `data-engineering-i1.g05_bronze.order_items`;

-- 4. Products Native Table
-- Clustered by product_category_name for dashboard drilldowns
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.products`
PARTITION BY DATE(_PARTITIONDATE)
CLUSTER BY product_category_name
OPTIONS (
  description = "Native products warehouse table clustered by category",
  require_partition_filter = FALSE
) AS
SELECT
  product_id,
  product_category_name,
  CAST(product_name_lenght AS INT64) AS product_name_length,
  CAST(product_description_lenght AS INT64) AS product_description_length,
  CAST(product_photos_qty AS INT64) AS product_photos_qty,
  CAST(product_weight_g AS NUMERIC) AS product_weight_g,
  CAST(product_length_cm AS NUMERIC) AS product_length_cm,
  CAST(product_height_cm AS NUMERIC) AS product_height_cm,
  CAST(product_width_cm AS NUMERIC) AS product_width_cm
FROM
  `data-engineering-i1.g05_bronze.products`;