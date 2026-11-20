# Warehouse tuning

Lesson 4: bronze made queryable in BigQuery, cheap, and capped.
Measured on 2026-11-20 in `data-engineering-i1` (europe-west1).

**How every number on this page was measured**

- **Bytes processed**, not bytes billed. BigQuery bills at least 10 MiB per
  query (`10485760 or higher required`, below), and our tables are smaller than
  that, so every billed figure would be the same.
- **Cache off** on every run (`bq query --nouse_cache`; in the console, untick
  *Use cached results*). Every job reports `cacheHit: false`.
- **Each run has its own job ID**, named `g05_l04_<what>_<when>`. Open it in the
  console (Job history) or with `bq show -j <id>`. All of them are listed in
  [`warehouse/measurements.csv`](../warehouse/measurements.csv).
- "Before" and "after" are the same rows in a different layout: the "before"
  tables come from [`warehouse/03_tuning_variants.sql`](../warehouse/03_tuning_variants.sql).

## 1 · What is loaded, and what stays external

Bronze stays in the bucket. What is loaded into `g05_warehouse` is the working
set: the tables the three questions below filter again and again. They come from
the connector's road (ADR-0003), through the external tables of
[`warehouse/00_bronze_airbyte_external.sql`](../warehouse/00_bronze_airbyte_external.sql),
and are built by [`warehouse/01_native_tables.sql`](../warehouse/01_native_tables.sql).

| Table | Loaded? | Rows | Why |
|---|---|---|---|
| `orders` | **Loaded** | 401,731 | Every question filters it by date |
| `order_items` | **Loaded** | 645,998 | Every question sums it; `order_date` copied in from `orders` at load, so it can be filtered by date too |
| `product` | **Loaded** | 171,432 (4 syncs × 42,858) | Joined for categories and prices; filtered by sync day |
| `customer` | External | | Personal data (name, phone, email), and no question needs it. Loading it would copy personal data for nothing |
| `customer_shipping`, `shipping_details` | External | | Country, for the star schema's grain, is lesson 5's join; no lesson 4 question reads it. Addresses are personal data too |
| `payment_details`, `review`, `product_reviews` | External | | No question reads them |
| `clickstream` | External | | No lesson 4 question reads it |

**Loaded as landed: the duplicates are still there.** The connector resends rows
(the boundary row of every sync, a partial first sync on 5 Nov, a full copy of
`product` at every sync), so `orders` holds 401,731 rows for 225,543 orders, and
`order_items` 645,998 rows for 413,890 distinct lines (jobs
`g05_l04_profile_orders_20261120_134818`, `g05_l04_profile_items_20261120_134820`).
Sums over these tables overstate the truth. Removing duplicates is lesson 5's
job; `_airbyte_extracted_at` is kept in every table so that it can keep the
latest copy. The measurements below are about **reading**, and stay valid.

Two choices made at load:

- **Money as `NUMERIC`.** Airbyte lands prices as `FLOAT`, which cannot hold
  euros exactly. Order-line prices all have two decimals; catalogue prices often
  have more (140,820 of 171,432 rows, job `g05_l04_profile_prices_20261120_160437`),
  so they are cast without rounding.
- **No `SELECT *`.** Every column is named: what the questions need, nothing
  personal they do not.

## 2 · Partitioning and clustering: what each change was worth

| Table | Change | Query | Bytes before | Bytes after | Ratio |
|---|---|---|---|---|---|
| `orders` | Load native (from external Parquet) | One month: `WHERE order_date BETWEEN '2026-08-01' AND '2026-08-31'` | 15,217,524 | 15,267,324 | **1.0x** |
| `orders` | Partition by day on `order_date` | Same month | 15,267,324 | 369,122 | **41.4x** |
| `orders` | Partition by month instead of day | Same month | 15,267,324 | 369,122 | **41.4x** |
| `orders` | Day instead of month | One day: `WHERE order_date = '2026-08-15'` | 369,122 | 12,578 | **29.3x** |
| `orders` | Cluster by `buyer_id` (on the daily partitions) | One customer's history: `WHERE buyer_id = 'AEMP3A7IKW37CMWFXNKXWW6HGJHA_1'` | 18,481,172 | 18,481,126 | **1.0x** |
| `orders` | Cluster by `buyer_id`, no partitions | Same customer | 18,481,172 | 18,481,172 | **1.0x** |
| `order_items` | Partition by day on `order_date` | Daily demand for a quarter (Q1 below) | 28,423,912 | 1,957,648 | **14.5x** |
| `order_items` | Cluster by `p_id` (on the daily partitions) | One product's daily sales: `WHERE p_id = 'B0BM4GX6TT'` | 18,087,944 | 18,012,904 | **1.0x** |
| `order_items` | Cluster by `p_id`, no partitions | Same product | 18,087,944 | 18,087,944 | **1.0x** |
| `product` | Partition by sync day (`synced_on`) | The current catalogue: `WHERE synced_on = '2026-11-19'` | 27,625,804 | 6,906,451 | **4.0x** |
| `product` | Cluster by `p_id` | One product in the current catalogue | 6,563,587 | 6,563,485 | **1.0x** |

Job IDs, in the order of the rows: `orders_month_ext` / `orders_month_flat`;
`orders_month_flat` / `orders_month_day`; `orders_month_flat` /
`orders_month_month`; `orders_oneday_month` / `orders_oneday_day`;
`orders_buyer_day` / `orders_buyer_clustered`; `orders_buyer_flat_20261120_160813` /
`orders_buyer_clusteronly`; `items_quarter_flat` / `items_quarter_day`;
`items_product_day` / `items_product_clustered`; `items_product_flat_20261120_160817` /
`items_product_clusteronly`; `product_latest_flat` / `product_latest_sync`;
`product_one_sync` / `product_one_clustered` (each prefixed `g05_l04_`, full IDs
in `measurements.csv`).

What the table says:

- **Loading native bought nothing by itself (1.0x).** Parquet is already
  columnar, so BigQuery reads only the columns asked for in both cases. What the
  load buys is the layout: partitions and clusters cannot be declared on files
  in a bucket.
- **Partitioning by date is the change that pays: 41.4x on a month of orders,
  14.5x on a quarter of order lines.** Every question filters by date, and the
  partitions let BigQuery skip every day outside the filter.
- **Day or month?** On a month-long question they read exactly the same bytes.
  On a one-day question the daily partitions read 29.3x less. We keep **day**:
  the ML team's grain is the day, and data arrives once a day. The cost: our
  days are small (1,108 partitions of 137 to 688 orders, 363 on average, from
  `INFORMATION_SCHEMA.PARTITIONS`), which is the "too fine" end of the scale.
  If the number of days grows past what a year of questions needs, monthly
  partitions would lose nothing on monthly questions.
- **Clustering bought nothing, anywhere (four 1.0x rows).** Not because of the
  daily partitions: clustering a table with no partitions gives the same 1.0x.
  The tables are simply too small. Clustering lets BigQuery skip blocks of
  storage whose key range cannot match, and tables of 25 MB (`orders`) and
  39 MB (`order_items`) give it nothing to skip. We keep the clustering declared: it changes nothing today,
  and the row above is the measurement to repeat when the tables grow.
- **The catalogue partitioned by sync day reads 4.0x less**, exactly one sync
  in four: "the current catalogue" is a filter on the latest partition.

## 3 · The materialised view for daily demand

[`warehouse/02_materialized_view.sql`](../warehouse/02_materialized_view.sql)
builds `mv_daily_demand`: units, revenue and order lines per **product per
day**, the ML team's grain. It reads `order_items` alone (it carries
`order_date`), so it needs no join, and it refreshes once a day, like the data.

**The collapse ratio**, `order lines / distinct (product, day)`, job
`g05_l04_collapse_ratio_20261120_160836`:

| Grain | Groups | Lines per row, as loaded (645,998 rows) | Lines per row, distinct lines (413,890) |
|---|---|---|---|
| Product, day | 361,932 | 1.78 | **1.14** |
| Product, ISO week | 228,513 | 2.83 | 1.81 |
| Product, month | 167,259 | 3.86 | 2.47 |

**At the daily grain the view saves almost nothing.** On real order lines it is
1.14 lines per row: most products sell at most once a day, so the stored result
is nearly the size of the table it summarises. The 1.78 on the table as loaded
comes only from the duplicates, and will fall to 1.14 when lesson 5 removes
them. The ratio does move with the grain, to 1.81 a week and 2.47 a month.

What it does on the forecast's question (Q1 below, a quarter of daily demand):

| | Bytes processed | Job |
|---|---|---|
| Base table, partitioned, before the view existed | 1,957,648 | `g05_l04_items_quarter_day_20261120_160720` |
| The view | 1,179,992 | `g05_l04_demand_quarter_mv_20261120_160940` |
| The same SQL on the base table, after the view existed | 1,179,992 | `g05_l04_demand_quarter_base_after_mv_20261120_160942` |

1.66x less, and the last row shows BigQuery **answering a query on the base
table from the view on its own** (the job's details list `mv_daily_demand` as
`chosen`). Nobody has to know the view exists to benefit from it.

**We keep it at the daily grain anyway, and this is what it costs.** The grain
is the one the forecast needs: a weekly view would collapse better but could
not answer a daily question. Its cost is a second copy of the demand (361,932
rows, 18.8 MB, against 38.8 MB for `order_items`) and a refresh each day. Its
gain, 1.66x today, is mostly the duplicates collapsing, and should shrink
towards the 1.14 ratio once they are gone. **What would make us drop it:** if,
after lesson 5, the view reads less than 1.2x fewer bytes than the partitioned
table on Q1, it no longer pays for its copy.

## 4 · Three questions, costed

The SQL is in [`warehouse/04_analytical_queries.sql`](../warehouse/04_analytical_queries.sql).
Every query filters on a partition column with literal dates (a filter BigQuery
cannot evaluate before reading, such as a subquery for the latest date, does not
prune) and names its columns. Untuned = the same SQL on the flat tables of
`03_tuning_variants.sql`. Cost at **$7.50 per TiB** (europe-west1, on demand):
bytes × 7.50 / 1,099,511,627,776.

| Question | Untuned bytes | Tuned bytes | Ratio | Tuned cost | Untuned cost |
|---|---|---|---|---|---|
| Q1 · Daily demand per product over a quarter (the forecast) | 28,423,912 | 1,179,992 | **24.1x** | $0.0000080 | $0.0001939 |
| Q2 · Revenue per category per month for 2025, at current catalogue | 33,224,008 | 10,533,392 | **3.2x** | $0.0000719 | $0.0002266 |
| Q3 · Top ten products by revenue over the last 30 days | 28,423,912 | 466,224 | **61.0x** | $0.0000032 | $0.0001939 |

Jobs: `g05_l04_Q1_tuned_20261120_161014`, `g05_l04_Q1_untuned_20261120_161016`,
`g05_l04_Q2_tuned_20261120_161018`, `g05_l04_Q2_untuned_20261120_161019`,
`g05_l04_Q3_tuned_20261120_161021`, `g05_l04_Q3_untuned_20261120_161023`.

- Q1 and Q3 were answered from the materialised view (BigQuery's choice, shown
  in each job's details); Q2 joins `product` and read the base tables.
- Q2 gains least: it reads a whole year of order lines, and the join to the
  catalogue cannot be answered from the view.
- **The euros round to nothing**; what is billed is in fact the 10 MiB minimum
  per query, $0.0000715. The ratio is what survives a change of scale: at a
  thousand times the data, Q3 untuned would cost 61 times what it costs tuned.

## 7 · The cap: `maximum_bytes_billed`

**Set to 50 MiB (52,428,800 bytes), in two places:**

1. **As the default for the `bq` command line**, in
   [`warehouse/bigqueryrc`](../warehouse/bigqueryrc), copied to `~/.bigqueryrc`
   (or passed with `--bigqueryrc`). Every `bq query` refuses to run above it.
2. **On individual queries** that need a different ceiling, with
   `--maximum_bytes_billed` on the command, or in the console under *More →
   Query settings → Advanced options → Maximum bytes billed*. A per-query value
   replaces the default for that query only.

Not set at project level: a quota on `data-engineering-i1` would cap every
group of the class, and is the project owner's decision, not ours.

**Why 50 MiB:** our largest tuned query reads 10.5 MB and our largest untuned
one 33.2 MB, so every legitimate question passes, with room for the tables to
grow. A careless query reading every column of the three tables needs 90 MiB
and is refused. It cannot be set below 10 MiB: BigQuery bills at least 10 MiB
per query, so a lower cap refuses everything.

**Seen to trip** (job `g05_l04_cap_trip_20261120_161202`), on
`SELECT * FROM orders JOIN order_items USING (order_id) JOIN product USING (p_id)`:

```
BigQuery error in query operation: Error processing job 'data-
engineering-i1:g05_l04_cap_trip_20261120_161202': Query exceeded limit for bytes
billed: 52428800. 94371840 or higher required.
```

And the floor (job `g05_l04_cap_floor_20261120_161203`): a one-day count that
reads 2,648 bytes, under a 1 MiB cap:

```
Query exceeded limit for bytes billed: 1048576. 10485760 or higher required.
```

The same count under the default cap runs, and is billed 10,485,760 bytes for
2,648 processed (job `g05_l04_cap_pass_20261120_161204`).

**What the cap does not do:** it stops one query, not a hundred small ones, and
it only applies where it is set. A query run in the console without the setting,
or from a script that does not pass it, is not capped. The budget alert of
lesson 9 is the other half.

**Trap found while testing:** the `gcloud` wrapper of `bq` replaces any project
written in the config file with the `gcloud` default project. On a machine whose
default project is another course's, queries ran there. Pass
`--project_id=data-engineering-i1` on every call.

## Deliverables 5 and 6

- On demand or capacity: [`docs/adr/0004-warehouse-pricing.md`](adr/0004-warehouse-pricing.md)
- What to check when a query gets slow: [`docs/runbooks/slow-query.md`](runbooks/slow-query.md)

## Rebuild from scratch

```bash
alias bqg='bq --project_id=data-engineering-i1 --location=europe-west1'
bqg query --use_legacy_sql=false < warehouse/00_bronze_airbyte_external.sql
bqg query --use_legacy_sql=false < warehouse/01_native_tables.sql
bqg query --use_legacy_sql=false < warehouse/02_materialized_view.sql
```

`02` must run after `01`: replacing a base table invalidates the view.
