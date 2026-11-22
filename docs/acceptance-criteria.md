# Acceptance criteria

What must be true for the warehouse to be usable, and the dbt test that checks
it on every `dbt build`. The tests sit in the `.yml` file next to each model,
in `transform/models/`.

## Checked by a test

| Criterion | Test | Where |
|---|---|---|
| Revenue is not double-counted by the twin orders | `assert_history_orders_halved`: exactly half of the history orders remain once the twins are removed, since every one of them appears twice (111,322 pairs found in our data on 2026-11-22); `unique` on `order_id` | [`tests/assert_history_orders_halved.sql`](../transform/tests/assert_history_orders_halved.sql), [`int_orders_without_twins`](../transform/models/intermediate/int_models.yml) |
| A join never counts an order line twice | `dbt_utils.unique_combination_of_columns` on `(order_id, product_id)` | [`fct_order_items`](../transform/models/marts/schema.yml) |
| Daily demand has one row per product, country and day | `dbt_utils.unique_combination_of_columns` on `(product_id, country, order_date)` | [`fct_daily_demand`](../transform/models/marts/schema.yml) |
| Every order line has a product | `relationships` from `product_id` to `dim_product` | [`fct_order_items`, `fct_daily_demand`](../transform/models/marts/schema.yml) |
| Every order date is a calendar day | `relationships` from `order_date` to `dim_date` | [`fct_order_items`, `fct_daily_demand`](../transform/models/marts/schema.yml) |
| Demand is split by a real country, one per buyer | `not_null` on `country`; `unique` on `customer_id` | [`fct_order_items`, `fct_daily_demand`](../transform/models/marts/schema.yml), [`int_customer_country`](../transform/models/intermediate/int_models.yml) |
| Units sold are positive | `dbt_utils.accepted_range`, minimum 1, on `quantity` | [`stg_order_items`](../transform/models/staging/stg_models.yml), [`fct_order_items`](../transform/models/marts/schema.yml) |
| Ratings are between 1 and 5 | `dbt_utils.accepted_range`, 1 to 5, on `rating` and on `average_rating` | [`stg_reviews`](../transform/models/staging/stg_models.yml), [`int_product_ratings`](../transform/models/intermediate/int_models.yml), [`dim_product`](../transform/models/marts/schema.yml) |
| Every product has a name | `not_null` on `product_name`, after trimming in `stg_products`. Set to warn, not fail: 6 products have no name in the source, and each build lists them | [`dim_product`](../transform/models/marts/schema.yml) |
| Reviews never copy a product | `unique` on `product_id` of the ratings, aggregated per product before the join, and of `dim_product` | [`int_product_ratings`](../transform/models/intermediate/int_models.yml), [`dim_product`](../transform/models/marts/schema.yml) |
| Silver holds one version of each fact | `unique` on the key of every staging model | [`stg_models.yml`](../transform/models/staging/stg_models.yml) |
| Orders are no more than a day old | `dbt source freshness` on `airbyte_orders` and `airbyte_order_items`: warn after 26 hours, error after 50 | [`sources.yml`](../transform/models/sources.yml) |
| The catalogue and the addresses are no more than a week old | `dbt source freshness` on `airbyte_product`, `airbyte_customer_shipping` and `airbyte_shipping_details`: warn after 3 days, error after 7 | [`sources.yml`](../transform/models/sources.yml) |
| Ratings are no more than two weeks old | `dbt source freshness` on `airbyte_review` and `airbyte_product_reviews`: warn after 7 days, error after 14 | [`sources.yml`](../transform/models/sources.yml) |

## Not checked by a test, and why

| Criterion | Why there is no test |
|---|---|
| Each kept order of the history is the original, not its twin | In 3 groups of 4 identical orders, two were placed within 4 days of each other, so which one is the twin cannot be told. `int_orders_without_twins` still keeps 2 of the 4, so units and revenue are right, but a kept date may be off by a few days |
| Passwords, card numbers and CVVs never reach the warehouse | Enforced before bronze: the connector never reads those columns (`ingestion/airbyte/`). A dbt test would only run after the data had arrived, and no model reads `customer` or `payment_details` |
| Demand is counted in the country the order was shipped to | Orders do not record their shipping address. The country used is the one of the buyer's default address (`int_customer_country`) |
| Freshness tells an outage from a quiet day | `dbt source freshness` only sees that the newest row is old. It cannot tell a stopped pipeline from a day with no orders without a heartbeat from the source |
| Review text leaks nothing sensitive | Free text cannot be checked with SQL assertions; it would need a classification scanner. `stg_reviews` keeps the text in silver, and no mart uses it |
