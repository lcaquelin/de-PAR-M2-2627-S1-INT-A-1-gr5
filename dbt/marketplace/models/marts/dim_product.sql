{{ config(materialized='table') }}

with products as (
    select * from {{ ref('stg_products') }}
)

select
    product_id,
    product_name,
    category_id as category,    
    price as catalogue_price
from products