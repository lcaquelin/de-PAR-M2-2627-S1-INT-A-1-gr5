-- Fact: one row per order line. GRAIN: (order_id, product_id).
--
-- Built on the orders without their twins (int_orders_without_twins): the lines
-- of a twin order find no order here and are left out, so each line of the
-- history is counted once.
--
-- Each line gets its order's date and its buyer's country. The country is the
-- one of the buyer's default address (int_customer_country): orders do not
-- record which address they were shipped to. The join to it cannot copy a
-- line, because int_customer_country has exactly one row per customer (tested).
--
-- A line keeps the country 'Unknown' when its buyer has no address yet (an
-- address synced late), or when buyer_id is empty (a deleted buyer: the
-- source sets buyer_id to NULL).

with order_items as (

    select * from {{ ref('stg_order_items') }}

),

orders as (

    select * from {{ ref('int_orders_without_twins') }}

),

customer_country as (

    select * from {{ ref('int_customer_country') }}

)

select
    -- Keys
    order_items.order_id,
    order_items.product_id,
    orders.customer_id,
    coalesce(customer_country.country, 'Unknown') as country,

    -- Date
    orders.order_date,

    -- Measures
    order_items.quantity,
    order_items.price_at_purchase as unit_price,
    cast(order_items.quantity * order_items.price_at_purchase as numeric) as line_total_amount

from order_items
inner join orders
    on order_items.order_id = orders.order_id
left join customer_country
    on orders.customer_id = customer_country.customer_id
