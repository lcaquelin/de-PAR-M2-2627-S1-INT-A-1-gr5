# ADR-0007: Make every rerun replace, never add: one file per day, and dbt tables rebuilt whole

- **Status:** proposed
- **Date:** 2026-11-24
- **Author:** Dhia Ben Cheikh
- **Lesson:** L07

## Context

Since lesson 7 the pipeline runs without a person: Airflow starts
`orchestration/dags/g05_daily.py` every day at 06:00 UTC, retries a failed
task twice, and a back-fill reruns any range of days on purpose. So the same
interval will run twice: after a retry, after a fix, in a back-fill. The
question this ADR answers is what that second run does to the data.

The DAG has three tasks:

| Task | Writes | Where |
|---|---|---|
| `extract_orders` | One day of orders, as Parquet | `gs://data-engineering-i1-g05/bronze/extract/orders_by_day/dt=<day>/` |
| `source_freshness` | Nothing outside its own container | |
| `dbt_build` | 10 views in `g05_silver`, 4 tables in `g05_gold` | BigQuery |

The facts that matter:

- **Old days do not change in the source.** Measured on 2026-11-23 on the
  company database: of the 2,960 consecutive pairs of orders made by the load
  generator, none gives the later order an earlier date. A day the generator
  has moved past receives no new orders, so reading it again gives the same
  rows.
- **BigQuery does not enforce uniqueness.** A primary key on a BigQuery table
  is a label, not a constraint (lesson 4): it cannot be the mechanism.
- **Bronze keeps what arrived** (`docs/architecture.md`, Layers): nothing that
  landed is deleted or changed. That rules out cleaning up older files of the
  same day to make a rerun look tidy.
- **Duplicates cost money here.** The order history already holds every
  order twice; lesson 4 showed what a doubled row does to revenue, and lesson
  5 built `int_orders_without_twins` to undo it.

## Options considered

| Option | Works when | Breaks when |
|---|---|---|
| Delete, then insert, by partition | The interval maps to one partition | An interval spans partitions, or the delete succeeds and the insert fails: the day is empty until someone notices. For files, it also deletes what bronze promised to keep |
| `MERGE` on a business key | You have a key you trust | The key is not unique, which lesson 5 tests for. Files have no `MERGE` |
| **Write a new version, then swap** | The thing replaced is small enough to write whole | Storage doubles during the swap |
| Accept duplicates | Never, here | Always: a retry or a back-fill counts the same orders again |

## Criteria

- **A failure halfway leaves the old version, not a hole or a double.** Only
  write-then-swap has no window where the data is missing or counted twice.
- **No key to trust in BigQuery.** Rules out leaning on uniqueness.
- **Size.** A day of orders is 236 to 281 rows (back-fill of 2026-09-15 to
  09-21, `docs/orchestration.md`); a full dbt build rewrites 4 tables and
  10 views in about a minute (`PASS=64`, 2026-11-24). Writing the whole thing
  again costs nothing worth saving.

## Decision

**Every writing task replaces what it writes, whole, and never adds to it.**

- **`extract_orders`: one file per day, with a fixed name.** In by-day mode
  (`EXTRACT_DAY` set by the DAG from `data_interval_start`), the script writes
  the day's orders to `dt=<day>/orders.parquet`. A rerun writes the same name:
  Cloud Storage replaces the object in one request, so a reader sees the old
  file or the new one, never half of one, and never two. Chosen over
  delete-then-insert, which would leave the day empty if the write failed.
- **`dbt_build`: views and tables replaced whole.** Staging and intermediate
  models are views (`CREATE OR REPLACE VIEW`), marts are tables built with
  `CREATE OR REPLACE TABLE` (ADR-0005). Each run rebuilds them from all of
  bronze; nothing is appended. Chosen over incremental models with a `MERGE`,
  which would need a trusted key and buy nothing at this size.
- **`source_freshness`: nothing to make safe.** It reads `_airbyte_extracted_at`
  and writes nothing outside its container.
- **And around them:** `max_active_runs=1`, so two runs never write at once;
  `catchup=False`, so switching the DAG on never queues a run per day since
  `start_date`.

Measured, not claimed: the same day (2026-09-20) extracted twice gave a file
with the same MD5 both times (`RL0jEFsXkr4tuFLEXbPNJg==`, 13,581 bytes) and one
object in the folder, not two (`docs/orchestration.md`).

## Consequences

- **Easier:** any day can be rerun, retried or back-filled without a cleanup
  step. The runbook's answer to "is it safe to re-run?" is yes, for every task
  (`docs/runbooks/failed-run.md`).
- **Harder:** a rerun overwrites. The previous version of a day's file is gone
  (the bucket's 7-day soft delete is the only way back), so a bad extract
  replaces a good one if it reads bad data.
- **The task we are least sure about: `dbt_build` in a back-fill.** It is safe
  to run twice, but it does not replay the past: dbt has no notion of the run's
  day, and rebuilds gold from all of bronze as it is *now*. Back-filling
  2026-09-15 runs today's gold seven times, not the gold of September 15th.
  For this pipeline that is what we want (gold is always the latest truth), but
  a question like "what did the forecast see on the 15th?" cannot be answered
  by a back-fill. It would need dated snapshots of gold.
- **Not covered by this ADR:** the cursor mode of `extract_orders.py` (no
  longer scheduled, still at-least-once) and the clickstream consumer, which
  runs outside the DAG (at-least-once by design, ADR-0003). Both may land a
  row twice; silver removes duplicates by key.
