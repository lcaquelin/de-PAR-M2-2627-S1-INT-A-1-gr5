-- L04 · Native BigQuery Tables for Albert's Marketplace (Group 05)
-- Target dataset: `data-engineering-i1.g05_warehouse` (region: europe-west1)
-- Orders and order_items come from legacy bronze landing.
-- Customer and product dimensions come from the Airbyte landing path (ADR-0003).

-- =============================================================================
-- 1. orders (Fact Table - Core Working Set)
-- 222,644 rows spanning 2023-09-15 to 2026-09-14.
-- Partitioned daily on order_date to enable partition pruning on date filters.
-- Clustered by buyer_id for fast customer history lookups.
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
-- 408,560 rows.
-- Clustered by p_id and order_id to optimize joins with orders and product dimension.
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
-- Source: Airbyte bronze road (ADR-0003). Passwords excluded at extraction.
-- Columns match data-dictionary.md: c_id, fname, lname, phone, email.
-- Clustered by c_id for fast joins.
-- =============================================================================
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.customer`
CLUSTER BY c_id
OPTIONS (
  description = "Native customer dimension from Airbyte sync clustered by c_id"
) AS
SELECT
  c_id,
  fname,
  lname,
  phone,
  email
FROM
  `data-engineering-i1.g05_bronze.airbyte_customer`;

-- =============================================================================
-- 4. product (Dimension Table - Working Set)
-- Source: Airbyte bronze road (ADR-0003).
-- Columns match data-dictionary.md: p_id, p_name, p_desc, price, qty, category_id.
-- Clustered by p_id.
-- =============================================================================
CREATE OR REPLACE TABLE `data-engineering-i1.g05_warehouse.product`
CLUSTER BY p_id
OPTIONS (
  description = "Native product dimension from Airbyte sync clustered by p_id"
) AS
SELECT
  p_id,
  p_name,
  p_desc,
  CAST(price AS NUMERIC) AS price,
  CAST(qty AS INT64) AS qty,
  CAST(category_id AS INT64) AS category_id
FROM
  `data-engineering-i1.g05_bronze.airbyte_product`;