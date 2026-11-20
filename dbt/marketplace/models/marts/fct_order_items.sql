{{ config(materialized='table') }}

with order_items as (
    select * from {{ ref('stg_order_items') }}
),

orders as (
    select * from {{ ref('stg_orders') }}
)

select
    -- Keys (Grain: order_id, product_id)
    oi.order_id,
    oi.product_id,
    o.customer_id,
    
    -- Dates
    o.order_date,
    
    -- Measures
    oi.quantity,
    oi.price_at_purchase as unit_price,
    cast(oi.quantity * oi.price_at_purchase as numeric) as line_total_amount

from order_items oi
inner join orders o
    on oi.order_id = o.order_id