with source as (
    select * from {{ source('g05_bronze', 'order_items') }}
),

renamed as (
    select
        cast(order_id as int64) as order_id,
        cast(p_id as string) as product_id,
        cast(qty as int64) as quantity,
        cast(price_at_purchase as numeric) as price_at_purchase
    from source
)

select * from renamed