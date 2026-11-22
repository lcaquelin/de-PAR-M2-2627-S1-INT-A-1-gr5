-- Staging for the link between products and their reviews, read from the
-- connector's road (bronze.airbyte_product_reviews).
--
-- Fixes:
--   1. Rows sent twice by the connector. Its cursor on review_id is inclusive
--      (>=), so each sync sends again the last link of the previous one
--      (ingestion/airbyte/README.md). Keeps one row per (p_id, review_id), the
--      key of the source table: the most recently extracted.
--   2. Types: every column cast to the type the source declares.
--
-- Left alone, with a reason:
--   - No other defect is recorded for this table (docs/data-dictionary.md).
--   - _csv_index does not exist on this road: it came only with the L02 CSV.

with source as (

    select * from {{ source('bronze', 'airbyte_product_reviews') }}

),

latest as (

    select *
    from source
    qualify row_number() over (
        partition by p_id, review_id
        order by _airbyte_extracted_at desc
    ) = 1

)

select
    cast(p_id as string) as product_id,
    cast(review_id as int64) as review_id
from latest
