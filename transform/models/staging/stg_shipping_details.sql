-- Staging for addresses, read from the connector's road
-- (bronze.airbyte_shipping_details).
--
-- Fixes:
--   1. Rows sent twice by the connector. Its cursor on address_id is inclusive
--      (>=), so each sync sends again the last address of the previous one
--      (ingestion/airbyte/README.md). Keeps one row per address_id: the most
--      recently extracted.
--   2. Personal data that no model needs: street_address, city, state, zip
--      and phone identify or locate a person (docs/data-dictionary.md). Only
--      address_id and country are brought into silver.
--
-- Left alone, with a reason:
--   - _csv_index does not exist on this road: it came only with the L02 CSV.

with source as (

    select * from {{ source('bronze', 'airbyte_shipping_details') }}

),

latest as (

    select *
    from source
    qualify row_number() over (
        partition by address_id
        order by _airbyte_extracted_at desc
    ) = 1

)

select
    cast(address_id as int64) as address_id,
    nullif(trim(cast(country as string)), '') as country
from latest
