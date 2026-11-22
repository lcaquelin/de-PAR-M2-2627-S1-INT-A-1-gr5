-- Dimension: one row per product. GRAIN: product_id.
--
-- From the latest copy of the catalogue (stg_products), with each product's
-- review count and average rating. The ratings are aggregated per product
-- first (int_product_ratings), so joining them cannot copy a product. A
-- product without reviews gets a count of 0 and no average.
--
-- A product with no name in the source keeps a NULL name: the not_null test on
-- product_name warns about it rather than hiding it.

with products as (

    select * from {{ ref('stg_products') }}

),

ratings as (

    select * from {{ ref('int_product_ratings') }}

)

select
    products.product_id,
    products.product_name,
    products.category_id,
    products.price as catalogue_price,
    coalesce(ratings.review_count, 0) as review_count,
    ratings.average_rating
from products
left join ratings
    on products.product_id = ratings.product_id
