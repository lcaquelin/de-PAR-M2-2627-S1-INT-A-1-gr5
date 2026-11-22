# ADR-0005: Staging and intermediate models as views, marts as tables

- **Status:** proposed
- **Date:** 2026-11-22
- **Authors:** Saumya Joshi, Louise Caquelin
- **Lesson:** L05

## Context

dbt builds silver and gold from the bronze external tables, which read the
connector's Parquet files at query time (ADR-0003, `warehouse/`). Each model
must be stored one way or another, and the choice is almost invisible in the
code: one config block in `transform/dbt_project.yml`.

The facts that matter:

- **Volume.** The connector's first sync, on 6 Nov, brought 224,237 orders,
  411,455 order lines, 42,858 products and 200,001 addresses
  (`ingestion/airbyte/README.md`). `product` syncs as a full copy every day, so
  its files grow by about 42,858 rows a day.
- **Build time.** `dbt build` takes 91 seconds for 14 models and 51 tests
  (measured by Louise on 22 Nov, once the twin orders were removed; 45 seconds
  before that, for 13 models and 48 tests; the first version, 8 models and 29
  tests, took about 15 seconds, measured by Dhia on 20 Nov). The marts it
  builds: `fct_order_items`, 209,600 rows, reading 98.5 MiB; `fct_daily_demand`,
  208,700 rows, reading 12.0 MiB; `dim_product`, 42,900 rows, reading 32.9 MiB.
- **Cost.** BigQuery is billed on demand, with a 50 MiB cap per query by
  default (ADR-0004). A view stores nothing but reads its sources again every
  time it is queried; a table is stored, and read cheaply.
- **Readers.** The ML team reads `fct_daily_demand` once a day, and analysts
  query gold. Nobody queries staging except dbt itself, once per build.
- **Freshness of the sources.** Airbyte syncs every 24 hours (ADR-0003), so
  bronze changes once a day at most.

## Options considered

| Option | For | Against |
|---|---|---|
| Everything as views | Always fresh; nothing stored | Every read of gold scans the bronze files again, deduplication windows included, every time |
| Everything as tables | Fast and cheap to read at every layer | Stale between runs, and every layer stored twice, staging included, though only dbt reads it |
| **Views, then tables** | Fresh staging, fast marts | A rebuild step, and marts only as fresh as the last `dbt build` |
| Incremental marts | Cheap rebuilds at scale | We must define what "new" means and handle late rows: an address that arrives late changes the country of past days |

## Criteria

- **Freshness needed.** Daily: the sources change once a day and the ML team
  reads once a day. Views everywhere buy a freshness nobody uses.
- **Read cost.** Gold is read many times, so it should be a table. Staging is
  read once per build, so a view costs one scan per build and no storage.
- **Storage.** Marts are small (one row per line, or per product, country and
  day); staging as tables would copy bronze into silver for no reader.
- **Simplicity.** A full rebuild of a minute and a half needs no incremental
  logic.

Views, then tables meets all four. Incremental marts would only win on
rebuild cost, which is not a problem at this size.

## Decision

Staging and intermediate models are views in `g05_silver`; marts are tables in
`g05_gold`, rebuilt in full by `dbt build`.

## Consequences

- **Easier:** staging logic can change without moving any data, and every read
  of gold scans a small table.
- **Harder:** gold is only as recent as the last `dbt build`, and nothing runs
  it on a schedule yet (lesson 7). Every build reads all the bronze files again
  through the staging views, and the product files grow every day.
- **To watch:** the time and the bytes billed of each build. `fct_order_items`
  reads 98.5 MiB, about twice the 50 MiB cap that ADR-0004 sets per query:
  removing the twins reads every order line a second time, through the view
  `int_orders_without_twins`. dbt does not apply that cap today, since the
  profile sets no `maximum_bytes_billed`. If we add it, this model is refused
  until the cap is raised for dbt or the model reads less.
- **What would change our mind:**
  - If the marts took an hour to rebuild, we would make `fct_order_items`
    incremental on `order_date`. It would cost us a definition of "new" and a
    look-back window for late lines and late addresses.
  - If the daily rescan of the product copies became the cost, we would make
    `stg_products` a table, paying its storage.
  - If removing the twins became the cost, we would make
    `int_orders_without_twins` a table: it would be computed once per build,
    instead of once for the mart and once more for each of its three tests.
  - If a consumer needed minute-fresh data, a daily batch could not serve it at
    all: we would need views over a streamed table, and pay a full scan on
    every read.
