with source as (
    select * from {{ source('g05_bronze', 'customer') }}
),

renamed as (
    select
        cast(c_id as string) as customer_id,
        cast(fname as string) as first_name,
        cast(lname as string) as last_name,
        cast(phone as string) as phone,
        cast(email as string) as email
    from source
)

select * from renamed