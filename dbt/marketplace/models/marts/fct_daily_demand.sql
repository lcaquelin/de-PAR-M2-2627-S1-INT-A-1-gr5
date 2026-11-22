-- Fact: daily demand. GRAIN: (product_id, country, order_date): one row per
-- product, per buyer country, per day, for the ML team's forecast.
--
-- Built by aggregating fct_order_items, so every line is counted once, in the
-- country of its buyer's default address.

with line_items as (

    select * from {{ ref('fct_order_items') }}

)

select
    -- Keys
    product_id,
    country,
    order_date,

    -- Measures
    sum(quantity) as total_units_ordered,
    sum(line_total_amount) as total_revenue,
    count(distinct order_id) as total_orders

from line_items
group by product_id, country, order_date
