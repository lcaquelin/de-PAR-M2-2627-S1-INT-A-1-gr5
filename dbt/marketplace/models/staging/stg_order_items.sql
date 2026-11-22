-- Staging for order lines, read from the connector's road
-- (bronze.airbyte_order_items).
--
-- Fixes:
--   1. Rows sent twice by the connector. Its cursor on order_id is inclusive
--      (>=), so the lines of the last order of each sync are sent again by the
--      next one (ingestion/airbyte/README.md). Keeps one row per
--      (order_id, p_id), the key of the source table: the most recently
--      extracted.
--   2. Types: every column cast to the type the source declares.
--
-- Left alone, with a reason:
--   - No other defect is recorded for this table (docs/data-dictionary.md):
--     the L02 file had no _csv_index either.

with source as (

    select * from {{ source('bronze', 'airbyte_order_items') }}

),

latest as (

    select *
    from source
    qualify row_number() over (
        partition by order_id, p_id
        order by _airbyte_extracted_at desc
    ) = 1

)

select
    cast(order_id as int64) as order_id,
    cast(p_id as string) as product_id,
    cast(qty as int64) as quantity,
    cast(price_at_purchase as numeric) as price_at_purchase
from latest
