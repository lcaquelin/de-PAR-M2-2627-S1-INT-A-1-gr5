# Airbyte connection: evidence

Connection `postgres-to-bronze-airbyte`, created 2026-11-06 in Airbyte 2.4.0
(abctl, local) on Dhia's machine. Screenshots of its Schema tab:

1. `1-streams-and-cursors.jpg`: the nine streams, their sync mode and cursor
2. `2-customer-pwd-deselected.jpg`: `customer`, with `pwd` deselected (5 of 6 fields)
3. `3-payment-details-card-deselected.jpg`: `payment_details`, with `card_no`
   and `cvv` deselected (3 of 5 fields)

## Settings

| Part | Setting |
|---|---|
| Source | PostgreSQL `marketplace` at `host.docker.internal:5433` (5432 until 2026-11-19, see `ingestion/schedule/README.md`), SSL disabled (local database, `ssl = off`), update method "user-defined cursor" |
| Destination | `gs://data-engineering-i1-g05/bronze/airbyte/`, region `europe-west1`, Parquet, SNAPPY |
| Schedule | Every 24 hours |
| Schema changes | Propagate field changes only |

| Stream | Sync mode | Cursor | Why |
|---|---|---|---|
| `orders`, `order_items` | Incremental, Append | `order_id` | Increases with every new order |
| `review`, `product_reviews` | Incremental, Append | `review_id` | Increases with every new review |
| `customer_shipping`, `shipping_details` | Incremental, Append | `address_id` | Increases with every new address |
| `payment_details` | Incremental, Append | `payment_id` | Increases with every new card |
| `customer` | Full refresh, Append | none | `c_id` is a random string: a new customer can sort below the last one synced, and an id cursor would miss it. 61 customers were added after the export |
| `product` | Full refresh, Append | none | `p_id` is not ordered either, and prices are changed in place: a daily snapshot keeps each day's prices |

## First sync, 2026-11-06

All nine streams synced: `customer` 130,827 rows, `customer_shipping` 200,001,
`order_items` 411,455, `orders` 224,237, `payment_details` 100,000, `product`
42,858, `product_reviews` 111,322, `review` 111,322, `shipping_details`
200,001.

The 20 Parquet files under `bronze/airbyte/` were downloaded and their schemas
read: none has a `pwd`, `card_no` or `cvv` column. Eleven of them are from an
earlier, partial sync on 2026-11-05 from Louise's machine, which stopped for
lack of memory; they overlap the first sync and stay in bronze as duplicates.
