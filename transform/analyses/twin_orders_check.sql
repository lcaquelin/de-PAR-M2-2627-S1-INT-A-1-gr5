-- Twin orders: the check that decided the rule of int_orders_without_twins.
--
-- Rule to check (albert-marketplace dataset card): every order of the history
-- appears twice; the twin has the same buyer, the same payment and the same
-- lines, and is dated 0 to 4 days after the original.
-- This query groups the orders that share buyer, payment and lines, then
-- counts how many groups have 1, 2, 3... orders, and how many days they span.
--
-- Run by Louise in the BigQuery console on 2026-11-22. Result:
--   orders_in_group | group_count | groups_within_4_days | min_days | max_days
--                 1 |       2,899 |                2,899 |        0 |        0
--                 2 |     110,940 |              110,940 |        0 |        4
--                 4 |         176 |                    3 |        1 |      923
--                 6 |           6 |                    0 |      301 |      966
--                 8 |           3 |                    0 |      444 |      871
-- 110,940 + 176 x 2 + 6 x 3 + 3 x 4 = 111,322 pairs: the 222,644 orders of the
-- history. The 2,899 single orders are the ones placed since the export.
--
-- dbt never builds this file: it lives in analyses/. To get SQL you can paste
-- in the BigQuery console, run `dbt compile --select twin_orders_check` from
-- transform/, then open
-- target/compiled/marketplace/analyses/twin_orders_check.sql.

with baskets as (

    -- One text per order listing its lines: product, quantity, price.
    select
        order_id,
        string_agg(
            concat(product_id, ':', cast(quantity as string), ':', cast(price_at_purchase as string)),
            ',' order by product_id
        ) as basket
    from {{ ref('stg_order_items') }}
    group by order_id

),

orders as (

    select
        stg_orders.order_id,
        stg_orders.customer_id,
        stg_orders.payment_id,
        stg_orders.order_date,
        baskets.basket
    from {{ ref('stg_orders') }} as stg_orders
    inner join baskets
        on stg_orders.order_id = baskets.order_id

),

look_alikes as (

    -- Orders with the same buyer, payment and lines.
    select
        customer_id,
        payment_id,
        basket,
        count(*) as orders_in_group,
        date_diff(max(order_date), min(order_date), day) as days_spanned
    from orders
    group by customer_id, payment_id, basket

)

select
    orders_in_group,
    -- Not "groups": that word is reserved in BigQuery.
    count(*) as group_count,
    countif(days_spanned between 0 and 4) as groups_within_4_days,
    min(days_spanned) as min_days,
    max(days_spanned) as max_days
from look_alikes
group by orders_in_group
order by orders_in_group
