with source as (
    select * from {{ source('g05_bronze', 'orders') }}
),

renamed as (
    select
        cast(order_id as int64) as order_id,
        cast(buyer_id as string) as customer_id,
        cast(discount_id as int64) as discount_id,
        cast(payment_id as int64) as payment_id,
        cast(order_date as date) as order_date
    from source
)

select * from renamed