# ADR-0002: Store bronze as snappy Parquet, partitioned by day

- **Status:** accepted
- **Date:** 2026-11-05
- **Author:** Dhia Ben Cheikh
- **Lesson:** L02

## Context

ADR-0001 put bronze in Cloud Storage. This decides how it is laid out in the
group bucket `gs://data-engineering-i1-g05`: file format, compression, and
partition key. Lesson 3 will append to this layout every day, so changing it
later means rewriting everything already there.

Facts, measured on 2026-11-05:

- **The data is small.** 27 tables, 206.3 MB as CSV. Three tables have a
  date: `orders` (`order_date`), `payment` (`created_at`), and `order_items`
  through its order. They cover 1,096 days.
- **The main reader filters by day.** The ML team's table is per day, and its
  first question is a range of days.
- **Bronze must hold what arrived**: no cleaning, no dropped columns, no
  changed values (L02 brief, ADR-0001).

## Options considered

| Option | For | Against |
|---|---|---|
| CSV, as exported | No conversion; readable by anything | No types, no column statistics: every query reads every byte. `orders`: 13,335,140 bytes as CSV |
| **Parquet, snappy** | Columnar, readers skip columns and row groups. `orders` in one file: 9,117,555 bytes (68% of CSV) | Not the smallest codec |
| Parquet, zstd | Smallest: `orders` 5,479,852 bytes (41% of CSV) | The whole bucket costs $0.0029 a month to store (`docs/costs.md`), so any saving is a fraction of that |
| **Partition by day** (`dt=YYYY-MM-DD`) | Matches the day filter; each daily load is one new folder; rerunning a day replaces one folder | 1,096 folders per dated table, small files |
| Partition by month | `orders`: 37 files of 272 KB median (measured locally, typed columns) | A one-day rerun means rewriting a month; a day query opens a month |
| No partition | One file per table; the lecture's advice below a few hundred MB | Every query reads all three years; nowhere for daily loads to land without rewriting the file |

## Evidence from the real bucket

Landed with `ingestion/land_export.py`: 3,312 objects, 154,194,974 bytes.

| Measure | Value |
|---|---|
| Files per dated table | 1,096 (one per day) |
| Median file, `orders` | 19,904 bytes |
| Median Parquet footer, `orders` | 7,131 bytes |

The same query through a BigQuery external table (`g05_bronze.order_items`),
cache off, timings from `INFORMATION_SCHEMA.JOBS_BY_USER`:

| Query | Bytes processed | Bytes billed | Elapsed |
|---|---|---|---|
| Units per day, one week (`WHERE dt BETWEEN ...`) | 6,651 | 10,485,760 | 343 ms |
| Units per day, all 1,096 days | 1,268,470 | 10,485,760 | 411 ms |

The day filter reads 191 times fewer bytes. Both are billed BigQuery's
10 MiB minimum, so at this size the gain is in work avoided, not money.

## Decision

- **Format:** Parquet, **snappy** compression.
- **Partition key:** **day**, `dt=YYYY-MM-DD`, for `orders` (`order_date`),
  `order_items` (its order's `order_date`) and `payment` (day of
  `created_at`). The original date columns stay unchanged; `dt` is only the key.
- **Other tables:** one file each, under `bronze/<table>/`.
- **Values:** every column stored as text, exactly as in the CSV. Types are
  applied in silver.

Two deliberate exceptions to "unchanged":

1. Columns named `pwd`, `card_no` or `cvv` are never read, in any table
   (ADR-0001). In this export they appear only in `customer` and
   `payment_details`. The script matches the names without spaces or case,
   so a column is caught wherever it appears. The bucket is readable across
   the class project (`infra/iam.md`), which makes this rule more important,
   not less.
2. The CSV's unnamed first column is kept as `_csv_index`, because BigQuery
   cannot read a column without a name.

## Consequences

- **Cheap:** reading one day or one week; adding a day (lesson 3); rerunning
  a day (lesson 7) by replacing one folder.
- **Awkward:**
  - Many small files. The footer is about a third of each daily file, still
    less than the data, which is the lecture's limit.
  - The three dated tables are larger than their CSV (`orders`: 22,881,614
    bytes over 1,096 files, against 13,335,140).
  - Writing bronze once costs more than storing it for a month
    (`docs/costs.md`).
  - Queries must cast text columns (`CAST(qty AS INT64)`).
- **What would force a rewrite:**
  - Queries that mostly filter by something other than day, such as by month
    or by product.
  - Daily files that stay small as the data grows, so that per-file overhead
    starts to exceed the data.
