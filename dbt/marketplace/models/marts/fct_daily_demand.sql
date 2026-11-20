{{ config(materialized='table') }}

with line_items as (
    select * from {{ ref('fct_order_items') }}
)

select
    -- Keys (Grain: product_id, country, order_date)
    product_id,
    'Unknown' as country,
    order_date,

    -- Measures
    sum(quantity) as total_units_ordered,
    sum(line_total_amount) as total_revenue,
    count(distinct order_id) as total_orders

from line_items
group by 1, 2, 3