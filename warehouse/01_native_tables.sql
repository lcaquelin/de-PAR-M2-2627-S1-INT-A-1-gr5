-- L04 · Native BigQuery Tables for Albert's Marketplace (Group 05)
-- Target dataset: `data-engineering-i1.g05_warehouse` (region: europe-west1)
-- Source: `data-engineering-i1.g05_bronze` external Parquet tables

-- =============================================================================
-- 1. orders (Fact Table - Core Working Set)
-- Partitioned daily on order_date to enable partition pruning on date ranges.
-- Clustered by buyer_id to optimize customer activity and cohort lookups.
-- =============================================================================
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.orders`
PARTITION BY order_date
CLUSTER BY buyer_id
OPTIONS (
  description = "Native orders table partitioned daily by order_date and clustered by buyer_id",
  require_partition_filter = FALSE
) AS
SELECT
  CAST(order_id AS INT64) AS order_id,
  buyer_id,
  CAST(discount_id AS INT64) AS discount_id,
  CAST(payment_id AS INT64) AS payment_id,
  PARSE_DATE('%Y-%m-%d', order_date) AS order_date
FROM
  `data-engineering-i1.g05_bronze.orders`;

-- =============================================================================
-- 2. order_items (Fact Table - Core Working Set)
-- Large transactional table (~408,560 rows).
-- Clustered by p_id (product id) and order_id to optimize joins with orders and product dimension.
-- Unpartitioned: order_items does not carry its own timestamp column.
-- =============================================================================
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.order_items`
CLUSTER BY p_id, order_id
OPTIONS (
  description = "Native order items table clustered by product p_id and order_id",
  require_partition_filter = FALSE
) AS
SELECT
  CAST(order_id AS INT64) AS order_id,
  p_id,
  CAST(qty AS INT64) AS qty,
  CAST(price_at_purchase AS NUMERIC) AS price_at_purchase
FROM
  `data-engineering-i1.g05_bronze.order_items`;

-- =============================================================================
-- 3. customer (Dimension Table - Working Set)
-- Clustered by buyer_id for fast point lookups and dimension joins.
-- Dimension tables have no partition column and must not use _PARTITIONDATE.
-- =============================================================================
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.customer`
CLUSTER BY buyer_id
OPTIONS (
  description = "Native customer dimension clustered by buyer_id"
) AS
SELECT
  buyer_id,
  email,
  buyer_postcode,
  country
FROM
  `data-engineering-i1.g05_bronze.customer`;

-- =============================================================================
-- 4. product (Dimension Table - Working Set)
-- Clustered by p_id to accelerate inventory, catalog, and order_items joins.
-- Dimension tables have no partition column and must not use _PARTITIONDATE.
-- =============================================================================
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.product`
CLUSTER BY p_id
OPTIONS (
  description = "Native product dimension clustered by product p_id"
) AS
SELECT
  p_id,
  product_name,
  category,
  CAST(base_price AS NUMERIC) AS base_price
FROM
  `data-engineering-i1.g05_bronze.product`;