# ADR-0003: Ingest the database by cursor and daily snapshot, the clickstream by stream; reject CDC for now

- **Status:** accepted
- **Date:** 2026-11-06
- **Authors:** Dhia Ben Cheikh, Louise Caquelin
- **Lesson:** L03

## Context

Bronze (ADR-0002) was filled once, by hand, from a frozen export. The shop never
stops: orders and customers are added, prices and shipment statuses are changed
in place, and the storefront emits click events on Kafka. Three roads now write
into bronze without a human, each under its own prefix: a connector
(`bronze/airbyte/`), a hand-written extractor (`bronze/extract/`) and a Kafka
consumer (`bronze/clickstream/`).

Facts that drive the choice, measured on 2026-11-06 on the local company stack
(albert-marketplace), unless stated otherwise:

- **A cursor misses updates.** On `product`, with `p_id` as cursor: one insert
  made a `>=` cursor return 2 rows (the new one and the boundary row, which it
  re-reads every run) and a `>` cursor 1 row. A price corrected on a product
  below the cursor was returned by neither.
- **The log sees everything, and costs a slot.** A replication slot recorded an
  insert, an update and a delete of a test product. Unread, it held 18,488 bytes
  of log just after, and 273,080 bytes about two minutes later, with 49 changes
  from the running shop waiting.
- **A stream duplicates on crash.** A consumer killed between writing a batch of
  200 events and committing its offset, then restarted, produced 2,047 rows for
  1,847 distinct events: exactly 200 duplicates, none lost.
- **Some ids do not grow.** `customer.c_id` and `product.p_id` are not ordered
  strings. 61 customers were added after the export, and a new `c_id` can sort
  below the last one synced.
- **The boundary matters on orders.** 234 orders share the latest
  `order_date`: a date cursor with `>=` would re-read them every run;
  `order_id >` re-reads none.
- **The consumers need data once a day** (ADR-0001). Nobody needs fresher.
- **The team runs everything on one laptop**, with no operations team.

## Options considered

| Source | Option | For | Against |
|---|---|---|---|
| Database tables | **Incremental, id cursor** (Airbyte "user-defined cursor") | Nothing to set up in the database; small daily volume | Misses updates and deletes (measured); the boundary row comes back every sync |
| Database tables | CDC (write-ahead log, replication slot) | Sees inserts, updates and deletes (measured) | A slot and a publication to create; an unread slot keeps the log growing (measured), on a laptop that is sometimes off |
| Database tables | Xmin (Postgres system column) | Sees updates without choosing a cursor | Still blind to deletes, and it hides the cursor's behaviour the course asks us to see |
| `customer`, `product` | **Full snapshot every sync** | Catches rows whose id does not grow, and each day's prices | A full copy every day (130,827 and 42,858 rows) |
| `orders` | **Hand-written extractor**, `order_id >` | We see and control the cursor, the retries and the credentials | Same blindness to updates as any cursor; ours to maintain |
| Clickstream | **Kafka consumer, write then commit** | Events land within about a minute; nothing lost on crash | Duplicates on crash (measured) |
| Clickstream | Commit then write | No duplicates | A crash loses the batch, silently |

## Decision

| Source | Road | Mode | Delivery guarantee |
|---|---|---|---|
| Seven database tables (`orders`, `order_items`, `review`, `product_reviews`, `customer_shipping`, `shipping_details`, `payment_details`) | Airbyte, every 24 h | Incremental, Append; cursor on the numeric id | At least once |
| `customer`, `product` | Airbyte, every 24 h | Full refresh, Append | At least once; a full copy each day |
| `orders` | `ingestion/extract_orders.py`, daily (`launchd`) | `order_id >` cursor, kept in the bucket; files written before the cursor is saved | At least once |
| Clickstream | `ingestion/consume_clickstream.py`, always on (`launchd`) | Validated against `clickstream.schema.json`, rejects to `bronze/_dlq/`; offset committed after the write | At least once |

`pwd`, `card_no` and `cvv` are deselected in the Airbyte connection itself
(evidence in `ingestion/airbyte/`); all 20 files of the first syncs were read
and none has those columns.

The extractor uses `psycopg` 3.3.8, a database driver with hand-written SQL, no
ORM. The consumer uses `confluent-kafka` 2.16.1. Versions are those installed
on the platform machine on 2026-11-06; they are pinned in lesson 6.

**Layout in bronze.** The extractor and the consumer follow ADR-0002: one
`dt=` folder per day, of `order_date` and of `event_time`. The connector does
not: Airbyte can only name its folders after the date of the sync, never after
a column of the data, so its files stay flat under `bronze/airbyte/<table>/`, one
file per sync. A folder per sync day would partition by a date nobody filters
on. ADR-0002 therefore applies to the files we write ourselves; for the
connector's tables, partitioning by `order_date` moves into the warehouse in
lesson 4.

All three roads run on one machine, the platform machine: each member's local
stack generates its own orders after the export (only 155 of 539 later orders
matched between two laptops), so bronze must be fed by one shop.

## Consequences

- **Easier:** daily loads with nothing to operate in the database; every road
  says what it duplicates, and silver removes duplicates by key (`order_id`,
  `event_id`, the table's primary key), keeping the latest landed copy.
- **Harder:**
  - Corrections and deletes on the seven cursor tables never reach bronze,
    and nothing reports it.
  - Bronze has two shapes: Airbyte adds four `_airbyte_*` columns, the
    extractor none (`docs/data-dictionary.md`). And two layouts: the
    connector's files are not partitioned, so a query on them in bronze
    reads every file.
  - Snapshots add a full copy of two tables every day.
- **To watch:**
  - The platform machine must be on: missed runs catch up at wake, but
    clickstream events older than Kafka's week are lost.
  - One HMAC key is left, Dhia's, used by the connector; it never expires
    and is deleted at the end of the course (`docs/ingestion-failure-modes.md`).
    Louise's was deleted on 2026-11-06.
  - No replication slot was left open.
- **What would force a change:**
  - If the warehouse must reflect price corrections or cancelled orders, CDC,
    with a slot that is read and monitored.
  - If the snapshot tables grow large, a real update timestamp in the source,
    to move them back to a cursor.
  - If a consumer needs data fresher than a day, the database roads move to a
    shorter schedule or to CDC (ADR-0001).
