-- Staging for reviews, read from the connector's road (bronze.airbyte_review).
--
-- Fixes:
--   1. Rows sent twice by the connector. Its cursor on review_id is inclusive
--      (>=), so each sync sends again the last review of the previous one
--      (ingestion/airbyte/README.md). Keeps one row per review_id: the most
--      recently extracted.
--   2. Blank review text: r_desc is empty in 14 rows of the export
--      (docs/data-dictionary.md). The text and the title are trimmed, and an
--      empty or blank one becomes NULL.
--   3. Types: every column cast to the type the source declares.
--
-- Left alone, with a reason:
--   - buyer_id (a pseudonym) is not brought into silver: no model needs to
--     know who wrote a review.
--   - seller_product_flag has one value, 'S', whose meaning is not documented
--     (docs/data-dictionary.md): not brought into silver.
--   - _csv_index does not exist on this road: it came only with the L02 CSV.

with source as (

    select * from {{ source('bronze', 'airbyte_review') }}

),

latest as (

    select *
    from source
    qualify row_number() over (
        partition by review_id
        order by _airbyte_extracted_at desc
    ) = 1

)

select
    cast(review_id as int64) as review_id,
    cast(rating as int64) as rating,
    nullif(trim(cast(title as string)), '') as review_title,
    nullif(trim(cast(r_desc as string)), '') as review_text
from latest
