-- L04 · Bronze tables over the connector's road (ADR-0003)
-- External tables: BigQuery reads the Parquet files in the bucket at query
-- time; nothing is copied. These are the "before" side of every measurement
-- in docs/warehouse-tuning.md.
-- L05 adds the two address tables, which give the country of each order in
-- fct_daily_demand, and the two review tables, which give each product its
-- average rating in dim_product.
-- Run with: bq query --use_legacy_sql=false < warehouse/00_bronze_airbyte_external.sql

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_orders`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/orders/*.parquet']);

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_order_items`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/order_items/*.parquet']);

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_product`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/product/*.parquet']);

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_customer`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/customer/*.parquet']);

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_customer_shipping`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/customer_shipping/*.parquet']);

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_shipping_details`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/shipping_details/*.parquet']);

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_review`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/review/*.parquet']);

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_product_reviews`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/product_reviews/*.parquet']);
