-- Staging for orders, read from the connector's road (bronze.airbyte_orders).
--
-- Fixes:
--   1. Rows sent twice by the connector. Airbyte's cursor is inclusive (>=),
--      so each sync sends again the last order of the previous one, and the
--      partial sync of 5 Nov left more copies (ingestion/airbyte/README.md).
--      Keeps one row per order_id: the most recently extracted.
--   2. Types: every column cast to the type the source declares.
--
-- Left alone, with a reason:
--   - discount_id is empty in every row of the export (docs/data-dictionary.md).
--     Kept, and nullable: the shop can still fill it. No mart uses it.
--   - _csv_index does not exist on this road: it came only with the L02 CSV.
--   - Every order appears twice in the history, with a twin dated a few days
--     later (albert-marketplace dataset card). The twins have their own
--     order_id, so this model cannot see them: they are removed in
--     int_orders_without_twins, which also needs the order lines.

with source as (

    select * from {{ source('bronze', 'airbyte_orders') }}

),

latest as (

    select *
    from source
    qualify row_number() over (
        partition by order_id
        order by _airbyte_extracted_at desc
    ) = 1

)

select
    cast(order_id as int64) as order_id,
    cast(buyer_id as string) as customer_id,
    cast(discount_id as int64) as discount_id,
    cast(payment_id as int64) as payment_id,
    cast(order_date as date) as order_date,
    _airbyte_extracted_at as extracted_at
from latest
