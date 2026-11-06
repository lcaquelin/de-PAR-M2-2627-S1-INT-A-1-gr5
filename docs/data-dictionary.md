# Data dictionary

Bronze, as landed in `gs://data-engineering-i1-g05/bronze/` from the legacy
CSV export (v1.0.0) on 2026-11-05. Row counts are from that landing.

**Every column of the lesson 2 landing is stored as text**, exactly as it arrived. The
"Type" column below is what the values look like; silver (lesson 5) casts them.

**Personal data**, the column that matters:

- **Yes**: identifies or contacts a person directly.
- **Pseudonym**: an identifier that joins back to a person. Still personal
  data under the GDPR.
- **Maybe**: free text, which can contain anything a customer wrote.
- **Secret, not landed**: never read from the export (ADR-0001, ADR-0002).
- **No**: nothing about a person.

`_csv_index` appears in 25 tables: the export's unnamed first column, a row
number written by the tool that made the CSV. Kept, renamed, not personal.
`dt` is the partition key added at landing, copied from the table's date.

## Customers and their details

### customer (130,766 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `c_id` | text, 25 to 36 chars, mostly 28 | Customer id | Pseudonym |
| `fname` | text | First name | Yes |
| `lname` | text | Last name | Yes |
| `phone` | text | Phone number | Yes |
| `email` | text | Email address | Yes |
| `pwd` | | Password, in plain text in the source | Secret, not landed |

### buyer (100,000 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `buyer_id` | text, 28 to 36 chars, mostly 28 | A customer who can buy; used in orders and reviews | Pseudonym |

### customer_shipping (200,001 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `address_id` | integer | Address id, joins `shipping_details` | No |
| `c_id` | text | Customer the address belongs to | Pseudonym |
| `is_default` | 0 or 1 | 1 for the customer's default address | No |

### shipping_details (200,001 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `address_id` | integer | Address id | No |
| `street_address` | text | Street and number | Yes |
| `city` | text | City | Yes |
| `state` | text | Region or state | Yes |
| `zip` | text | Postal code | Yes |
| `country` | text, 6 values | Country name; with city and postal code it helps locate a person | No |
| `phone` | text | Phone number at that address | Yes |

### customer_payment (100,000 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `payment_id` | integer | Saved payment method, joins `payment_details` | No |
| `c_id` | text | Customer who owns it | Pseudonym |
| `is_default` | 0 or 1 | Default payment method (always 1 in this export) | No |

### payment_details (100,000 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `payment_id` | integer | Saved payment method id | No |
| `card_no` | | Card number | Secret, not landed |
| `cvv` | | Card security code | Secret, not landed |
| `expiry_date` | date | Card expiry date | Yes (card data) |
| `billing_address` | text | Billing address | Yes |

### subscription (50,091 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `subscription_id` | integer | Subscription id | No |
| `c_id` | text, 28 to 32 chars, mostly 28 | Subscribed customer; every value matches a `customer.c_id` | Pseudonym |
| `start_date` | date | Start | No |
| `end_date` | date | End | No |

## Orders and payments

### orders (222,644 rows, partitioned by `dt` = `order_date`)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `order_id` | integer | Order id | No |
| `buyer_id` | text | Who ordered | Pseudonym |
| `discount_id` | integer | Discount applied (empty in every row of this export) | No |
| `payment_id` | integer | Saved payment method used | No |
| `order_date` | date | Day the order was placed | No |

### order_items (408,560 rows, partitioned by `dt` = the order's `order_date`)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `order_id` | integer | Order the line belongs to | No |
| `p_id` | text, 10 chars | Product | No |
| `qty` | integer, 1 to 12 | Units bought | No |
| `price_at_purchase` | decimal | Unit price paid | No |

No `_csv_index`: this file had no unnamed column.

### payment (222,644 rows, partitioned by `dt` = day of `created_at`)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `transaction_id` | integer | Payment transaction id | No |
| `order_id` | integer | Order paid | No |
| `payment_id` | integer | Saved payment method used | No |
| `amount` | decimal | Amount paid, euros | No |
| `method` | text | Payment method (one value: Credit Card) | No |
| `status` | text | Payment status (one value: completed) | No |
| `created_at` | timestamp | When the payment was made | No |

No `_csv_index`: this file had no unnamed column.

### shipment (408,560 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `shipping_id` | integer | Shipment id | No |
| `order_id` | integer | Order shipped | No |
| `p_id` | text | Product shipped | No |
| `carrier_id` | integer | Carrier, joins `carrier` | No |
| `shipment_type` | text | One value, `NP`; meaning not documented | No |
| `status` | text, 3 values | Current status; overwritten in the source | No |
| `est_delivery_date` | date | Estimated delivery | No |
| `actual_delivery_date` | date | Actual delivery; empty in 3,881 rows | No |

### carrier (4 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `carrier_id` | integer | Carrier id | No |
| `carrier_name` | text | Carrier name | No |

## Catalogue and sellers

### product (42,858 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `p_id` | text, 10 chars | Product id | No |
| `p_name` | text | Product name; empty in 6 rows | No |
| `p_desc` | JSON text | Product attributes (brand and others) | No |
| `price` | decimal | Current catalogue price; overwritten in the source | No |
| `qty` | integer | Units in stock | No |
| `category_id` | integer | Category, joins `category` | No |

### category (2 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `category_id` | integer | Category id | No |
| `name` | text | Category name | No |
| `c_desc` | text | Category description | No |

### product_images (186,837 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `p_id` | text | Product | No |
| `p_image` | URL | Product image link | No |

### seller (30,766 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `seller_id` | text, 30 chars (one of 25) | Seller id | No |
| `seller_type` | text, 2 values | Kind of seller | No |
| `seller_name` | text | Seller name; empty in every row | Maybe (a sole trader's name is a person's name) |

### seller_products (46,593 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `seller_id` | text | Seller | No |
| `p_id` | text | Product the seller offers | No |

## Reviews

### review (111,322 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `review_id` | integer | Review id | No |
| `buyer_id` | text | Author | Pseudonym |
| `r_desc` | free text | Review body; empty in 14 rows | Maybe |
| `title` | free text | Review title | Maybe |
| `rating` | integer, 1 to 5 | Stars | No |
| `seller_product_flag` | text | One value, `S`; meaning not documented | No |

### product_reviews, seller_reviews (111,322 rows each)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `p_id` / `seller_id` | text | Product or seller reviewed | No |
| `review_id` | integer | Review | No |

### review_images (119,382 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `review_id` | integer | Review | No |
| `review_img` | URL | Photo a customer attached | Maybe (a photo can show a person) |

## Other

### wishlist_item (24,810 rows)

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `product_id` | text | Product wished for | No |
| `buyer_id` | text | Whose wishlist | Pseudonym |

### Empty in this export (0 rows)

Landed with their columns, so a later load has somewhere to go:

| Table | Columns | Personal data |
|---|---|---|
| `cart` | `cart_id`, `buyer_id`, `total_qty`, `total_price` | `buyer_id`: Pseudonym |
| `cart_items` | `cart_id`, `p_id`, `qty` | No |
| `daily_deals` | `p_id`, `deal_date`, `discount` | No |
| `discount` | `discount_id`, `discount_name`, `d_desc`, `discount_amt` | No |
| `returns` | `return_id`, `buyer_id`, `p_id`, `order_id` | `buyer_id`: Pseudonym |


## Clickstream (lesson 3)

### clickstream (`bronze/clickstream/`, partitioned by `dt` = day of `event_time`)

Written by `ingestion/consume_clickstream.py` from the Kafka topic
`clickstream`: one row per event that passed `ingestion/clickstream.schema.json`
(`schema_version` 1). The event's fields are stored as text, like the rest of
bronze; a field the event type does not carry is left empty.

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `schema_version` | integer, 1 | Shape of the event; picks the JSON Schema that checks it | No |
| `event_id` | UUID | Event id, set by the producer; the key that removes duplicates in silver | No |
| `event_type` | text: `product_viewed`, `added_to_cart`, `order_placed` | What the buyer did | No |
| `event_time` | timestamp, UTC, ISO 8601 | When it happened, on the shop's simulated clock; gives `dt` | No |
| `emitted_at` | timestamp, UTC, ISO 8601 | When the producer sent it, on the real clock | No |
| `session_id` | UUID | One shopping visit, shared by all its events | Pseudonym: it ties a visit's events to a `buyer_id`, so to a person |
| `buyer_id` | text, up to 40 chars | Who did it: `buyer.buyer_id`, the same id as `customer.c_id` | Pseudonym |
| `p_id` | text, 10 chars | Product viewed or added (`product_viewed`, `added_to_cart`) | No |
| `price` | decimal | Unit price, in euros (`product_viewed`, `added_to_cart`) | No |
| `qty` | integer, 1 or more | Units added to the cart (`added_to_cart`) | No |
| `order_id` | integer | Order created at checkout (`order_placed`); joins `orders.order_id` | No |
| `payment_method` | text: `Credit Card`, `PayPal` | How the order was paid (`order_placed`) | No |
| `amount` | decimal | Total paid (`order_placed`) | No |
| `currency` | text, always `EUR` | Currency of `amount` and of the prices (`order_placed`) | No |
| `items` | JSON text: a list of `{p_id, qty, price}` | The order lines (`order_placed`) | No |
| `_kafka_partition` | integer, 0 to 2 | Kafka partition the event was read from. Added by the consumer, stored as an integer | No |
| `_kafka_offset` | integer | Position of the event in that partition. With `_kafka_partition`, identifies a row written twice. Added by the consumer, stored as an integer | No |

Rejected events are not here but in `bronze/_dlq/clickstream/`, one JSON file
each, with `row` (the message as received), `reason`, `rejected_at`, `topic`,
`partition` and `offset`. A rejected row can still carry a `buyer_id` or a
`session_id`, so the dead letter queue holds pseudonyms too.


## Which road wrote what

Bronze does not have one shape. Each road writes under its own prefix, adds
its own columns and stores values its own way, so whoever models silver must
know which road a table came from.

| Road | Where in bronze | Tables | Columns it adds | Values |
|---|---|---|---|---|
| Hand landing, lesson 2 (`ingestion/land_export.py`) | `bronze/<table>/`, by `dt=` for the three dated tables | The 27 tables of the CSV export above | `_csv_index` | Text |
| Connector (Airbyte) | `bronze/airbyte/<table>/`, not partitioned: one file per sync, named by the sync date (`YYYY_MM_DD_<epoch>_<n>.parquet`), so a query cannot skip by day (ADR-0003) | `orders`, `order_items`, `review`, `product_reviews`, `product`, `customer_shipping`, `shipping_details`, and `customer` and `payment_details` without `pwd`, `card_no` and `cvv` | The four `_airbyte_*` columns below | Typed by Airbyte from the database's column types |
| Extractor (`ingestion/extract_orders.py`) | `bronze/extract/orders/dt=<order_date>/` | `orders` | None | Typed as the database returns them (integers, dates), not text |
| Consumer (`ingestion/consume_clickstream.py`) | `bronze/clickstream/dt=<event_time day>/` | Clickstream events | `_kafka_partition`, `_kafka_offset` | Text, except those two integers |

`orders` arrives by three roads: the lesson 2 landing, the connector and the
extractor. Silver must pick one of them, or merge them by `order_id`.

The warehouse tables loaded from the connector's road (lesson 4) are where
`orders` gets partitioned by `order_date`, since its files in bronze are not.

### Columns added by the connector

| Column | Type | Meaning | Personal data |
|---|---|---|---|
| `_airbyte_raw_id` | UUID | Random id Airbyte gives each record it writes: two copies of the same row get two different ids | No |
| `_airbyte_extracted_at` | timestamp with time zone | When Airbyte read the record from PostgreSQL | No |
| `_airbyte_meta` | JSON object | `sync_id`, the sync that wrote the record (it only grows), and `changes`, what Airbyte altered in the record, such as a value set to null because it did not fit | No |
| `_airbyte_generation_id` | number | Goes up each time the stream is refreshed: it tells the rows of an older full reload from newer ones | No |