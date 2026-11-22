-- Staging for the link between customers and their addresses, read from the
-- connector's road (bronze.airbyte_customer_shipping).
--
-- Fixes:
--   1. Rows sent twice by the connector. Its cursor on address_id is inclusive
--      (>=), so each sync sends again the last address of the previous one
--      (ingestion/airbyte/README.md). Keeps one row per (address_id, c_id), the
--      key of the source table: the most recently extracted.
--   2. is_default is the text '0' or '1' (docs/data-dictionary.md): turned
--      into a boolean.
--
-- Left alone, with a reason:
--   - A change of default address is never synced: an id cursor cannot see a
--     row updated in place (docs/ingestion-failure-modes.md). The flag stays
--     as it was when the address was first synced.
--   - _csv_index does not exist on this road: it came only with the L02 CSV.

with source as (

    select * from {{ source('bronze', 'airbyte_customer_shipping') }}

),

latest as (

    select *
    from source
    qualify row_number() over (
        partition by address_id, c_id
        order by _airbyte_extracted_at desc
    ) = 1

)

select
    cast(address_id as int64) as address_id,
    cast(c_id as string) as customer_id,
    trim(cast(is_default as string)) = '1' as is_default
from latest
