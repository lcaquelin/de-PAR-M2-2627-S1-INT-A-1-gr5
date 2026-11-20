with source as (
    select * from {{ source('g05_bronze', 'product') }}
),

renamed as (
    select
        cast(p_id as string) as product_id,
        cast(p_name as string) as product_name,
        p_desc as product_desc_json,
        cast(price as numeric) as price,
        cast(qty as int64) as stock_quantity,
        cast(category_id as int64) as category_id
    from source
)

select * from renamed