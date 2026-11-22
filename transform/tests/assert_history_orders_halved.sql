-- Acceptance criterion: revenue is not double-counted by the twin orders.
--
-- Every order of the history appears exactly twice (albert-marketplace dataset
-- card; 111,322 pairs found in our data on 2026-11-22). Once the twins are
-- removed, exactly half of the history orders must remain. This test returns a
-- row, and fails, when that is not the case.

with history_in as (

    select count(*) as orders
    from {{ ref('stg_orders') }}
    where order_id <= {{ var('last_history_order_id') }}

),

history_kept as (

    select count(*) as orders
    from {{ ref('int_orders_without_twins') }}
    where order_id <= {{ var('last_history_order_id') }}

)

select
    history_in.orders as history_orders,
    history_kept.orders as kept_orders
from history_in
cross join history_kept
where history_kept.orders * 2 != history_in.orders
