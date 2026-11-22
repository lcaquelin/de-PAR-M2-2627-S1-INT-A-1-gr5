-- One country per customer: the country of their default address.
--
-- The fan-out, handled by a rule in the data: a customer can have several
-- addresses (200,001 addresses in the export), so joining orders to addresses
-- directly would copy each order line once per address. is_default marks the
-- one address to use. If a customer has no default address, or more than one,
-- the lowest address_id breaks the tie, so the result is still exactly one row
-- per customer (tested in int_models.yml).
--
-- All of a customer's addresses are in one country (albert-marketplace dataset
-- card), so the tie-break never changes the country, only which row carries it.

with customer_addresses as (

    select * from {{ ref('stg_customer_shipping') }}

),

addresses as (

    select * from {{ ref('stg_shipping_details') }}

)

select
    customer_addresses.customer_id,
    addresses.country
from customer_addresses
inner join addresses
    on customer_addresses.address_id = addresses.address_id
qualify row_number() over (
    partition by customer_addresses.customer_id
    order by customer_addresses.is_default desc, customer_addresses.address_id
) = 1
