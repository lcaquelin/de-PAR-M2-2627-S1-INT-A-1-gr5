-- Orders without their twins. GRAIN: order_id.
--
-- A table, unlike the other intermediate models (ADR-0005): as a view, the
-- deduplication below ran four times per build, once for fct_order_items and
-- once for each of its three tests (269 MiB billed out of 864 MiB on
-- 2026-11-24). As a table it runs once. Measured in docs/costs.md (L09).
{{ config(materialized='table') }}
--
-- Fixes the defect recorded in the dataset card of albert-marketplace: every
-- order of the history appears twice. The twin has the same buyer, the same
-- payment and the same lines, is dated 0 to 4 days later, and has its own
-- order_id, so stg_orders cannot see it on its own: it takes the lines too.
--
-- Checked on our data on 2026-11-22 (docs/acceptance-criteria.md). Grouping the
-- orders by buyer, payment and lines gives:
--   - 110,940 groups of 2 orders, all 0 to 4 days apart: an order and its twin;
--   - 176 groups of 4, 6 of 6 and 3 of 8, spread over months: a buyer who
--     ordered the same basket again, each order with its twin;
--   - 2,899 single orders: the orders placed since the export.
-- That is 111,322 pairs, exactly the 222,644 orders of the history.
--
-- Rule: among the history orders (order_id up to last_history_order_id, the
-- last order of the export, in dbt_project.yml), each group is sorted by date,
-- then order_id. The 1st, 3rd, 5th... order is kept as the original; the 2nd,
-- 4th, 6th... is its twin and is dropped. Orders placed since the export have
-- no twin and are all kept.
--
-- Limit: in 3 groups of 4, two identical orders were placed within 4 days of
-- each other, so which one is the twin cannot be told. The rule still keeps 2
-- of the 4, so the units and the revenue are right; a kept date may be off by
-- a few days.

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
        stg_orders.*,
        baskets.basket
    from {{ ref('stg_orders') }} as stg_orders
    left join baskets
        on stg_orders.order_id = baskets.order_id

),

history_ranked as (

    select
        *,
        row_number() over (
            partition by customer_id, payment_id, basket
            order by order_date, order_id
        ) as position_in_group
    from orders
    where order_id <= {{ var('last_history_order_id') }}

)

-- The originals of the history: odd positions in their group.
select order_id, customer_id, discount_id, payment_id, order_date, extracted_at
from history_ranked
where mod(position_in_group, 2) = 1

union all

-- The orders placed since the export: no twins.
select order_id, customer_id, discount_id, payment_id, order_date, extracted_at
from orders
where order_id > {{ var('last_history_order_id') }}
