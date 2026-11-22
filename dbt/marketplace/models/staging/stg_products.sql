-- Staging for products, read from the connector's road (bronze.airbyte_product).
--
-- Fixes:
--   1. One full copy of the catalogue per sync. product syncs as Full refresh
--      Append (ingestion/airbyte/README.md), so every sync adds every product
--      again. Keeps one row per p_id, from the latest copy: today's name,
--      category and catalogue price.
--   2. Empty names: p_name is empty in 6 rows of the export
--      (docs/data-dictionary.md). The name is trimmed, and an empty or blank
--      name becomes NULL, so the not_null test on dim_product can see it.
--   3. Types: every column cast to the type the source declares.
--
-- Left alone, with a reason:
--   - price is overwritten in the source (docs/data-dictionary.md): only the
--     latest catalogue price is kept here. The price an item was sold at is
--     price_at_purchase, in stg_order_items.
--   - _csv_index does not exist on this road: it came only with the L02 CSV.

with source as (

    select * from {{ source('bronze', 'airbyte_product') }}

),

latest as (

    select *
    from source
    qualify row_number() over (
        partition by p_id
        order by _airbyte_extracted_at desc
    ) = 1

)

select
    cast(p_id as string) as product_id,
    nullif(trim(cast(p_name as string)), '') as product_name,
    cast(p_desc as string) as product_desc_json,
    cast(price as numeric) as price,
    cast(qty as int64) as stock_quantity,
    cast(category_id as int64) as category_id
from latest
