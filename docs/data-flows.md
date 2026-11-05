# Data flows

One row per flow: where the data comes from, what it is, who uses it, how often
it moves, and in which format. Rows 1 to 8 exist today; row 9 is what the ML
team asked for and does not exist yet.

Figures are from the company's legacy CSV export (dataset v1.0.0), profiled on
2026-10-29 with pandas: 27 tables, 206.3 MB of CSV, 222,644 orders between
2023-09-15 and 2026-09-14, so 203.1 orders a day on average and 402 at most.

| # | Source | Data | Consumer | Frequency | Format | Notes |
|---|---|---|---|---|---|---|
| 1 | Storefront checkout (API) | Orders, order lines, payment, stock decrement | PostgreSQL `marketplace` | Continuous, one transaction per checkout | Database writes | `orders`, `order_items`, `payment`, `product.qty`. ACID: an order that would take stock below zero rolls back whole |
| 2 | Storefront accounts (API) | Customers, addresses, saved cards, subscriptions | PostgreSQL | Continuous | Database writes | `customer` holds `pwd` in plain text; `payment_details` holds `card_no` and `cvv` |
| 3 | Storefront reviews (API) | Rating, title, review text, photo links | PostgreSQL | Continuous | Database writes | `review`, `product_reviews`, `review_images`. Free text and image URLs |
| 4 | Sellers (catalogue) | Products, prices, stock, who sells what | PostgreSQL | On change | Database writes | `product`, `seller`, `seller_products`, `category`. `product.price` is updated in place, so past catalogue prices are lost; each order line keeps the price paid in `order_items.price_at_purchase` |
| 5 | Warehouse process (API `/warehouse/advance`) | Shipment status: processing, in transit, delivered | PostgreSQL | Continuous | Database updates | `shipment`: rows are updated in place, so past statuses are lost |
| 6 | Storefront sessions | Clickstream events: `product_viewed`, `added_to_cart`, `order_placed` | Kafka topic `clickstream` (no consumer yet) | Continuous | JSON, `schema_version` 1, keyed by `buyer_id` | Carries `buyer_id`, `session_id`, `event_time` and `emitted_at` |
| 7 | PostgreSQL | Any table the analysts need | Analysts | On demand | SQL queries | Run against the tables checkout writes to |
| 8 | PostgreSQL | Every table, whole | Analysts' spreadsheets | Nightly | CSV export, one file per table | Includes `pwd`, `card_no` and `cvv`: the export copies everything |
| 9 | *(wanted)* the platform | Units sold per product, per country, per day | ML team (demand forecast) | Daily | A gold table | Does not exist yet. See [the star schema sketch](model/star-daily-demand.md) |

## Under the matrix, answer

**Which flows carry personal data?**
Flows 2, 7 and 8 carry it directly: names, phone numbers, e-mail addresses,
postal addresses, plain-text passwords, card numbers and CVVs. Flow 3 carries
`buyer_id` and free text that may name a person. Flow 6 carries `buyer_id` and
`session_id`: they are pseudonyms, not names, but they can be joined back to a
customer, so under the GDPR they are still personal data. Flow 8 is the worst:
it puts passwords and card numbers in a file on an analyst's machine every
night. Flow 1 carries `buyer_id` on every order, so it is personal data too.

**Which consumers read directly from a system that also serves customers?**
The analysts (flow 7) and the nightly export (flow 8). Both read the same
PostgreSQL database the checkout writes to, so a heavy report competes with
customers paying.

**Where could the same figure be computed twice, in two different ways?**
Revenue. It can be summed from the order lines (`qty × price_at_purchase`), from
`payment.amount`, or from the `amount` of `order_placed` events. For 2025 the
first two agree (€12,986,430.85 each, 74,187 orders). The disagreement comes
from duplicates: the order history contains orders that were loaded more than
once, and nobody has written down the rule for removing them. An analyst on SQL
(flow 7) and one on the CSV (flow 8) can each pick a rule, and get a different
"revenue last year". Units sold per product per day, the ML team's figure, has
the same problem. The platform fixes this once, in silver: the rule is decided
in lesson 5.
