-- L04 · Bronze tables over the connector's road (ADR-0003)
-- External tables: BigQuery reads the Parquet files in the bucket at query
-- time; nothing is copied. These are the "before" side of every measurement
-- in docs/warehouse-tuning.md.
-- Run with: bq query --use_legacy_sql=false < warehouse/00_bronze_airbyte_external.sql

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_orders`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/orders/*.parquet']);

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_order_items`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/order_items/*.parquet']);

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_product`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/product/*.parquet']);

CREATE OR REPLACE EXTERNAL TABLE `data-engineering-i1.g05_bronze.airbyte_customer`
OPTIONS (format = 'PARQUET', uris = ['gs://data-engineering-i1-g05/bronze/airbyte/customer/*.parquet']);
