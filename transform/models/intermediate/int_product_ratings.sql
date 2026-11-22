-- One row per reviewed product: how many reviews it has, and its average rating.
--
-- The fan-out, handled by aggregating first: a product can have many reviews,
-- and no rule in the data picks one of them. Joining products to reviews
-- directly would copy each product once per review. So the reviews are
-- counted and averaged per product here, and dim_product joins this one row
-- per product (tested in int_models.yml).

with product_reviews as (

    select * from {{ ref('stg_product_reviews') }}

),

reviews as (

    select * from {{ ref('stg_reviews') }}

)

select
    product_reviews.product_id,
    count(*) as review_count,
    avg(reviews.rating) as average_rating
from product_reviews
inner join reviews
    on product_reviews.review_id = reviews.review_id
group by product_reviews.product_id
