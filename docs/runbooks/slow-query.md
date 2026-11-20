# Runbook: a query got slow

A question on `g05_warehouse` that took two seconds now takes two minutes, or
costs far more than it did. Work down the steps in order: the cheapest and most
likely come first. Each one says what it rules in or out and where to go next.
Stop at the first step that explains it.

**You need:** the job ID of the slow run, and if you can find it, the job ID of
an earlier run that was fast. Every number below for "normal" was measured on
2026-11-20 (`docs/warehouse-tuning.md`).

**Where jobs are:** BigQuery in the console → the **Job history** panel at the
bottom → **Personal history** (your runs) or **Project history** (everyone's) →
click the job. Or from a terminal:

```bash
bq --project_id=data-engineering-i1 --location=europe-west1 show -j <job_id>
```

To list recent runs of the same query with their bytes and cache status:

```sql
SELECT job_id, creation_time, total_bytes_processed, cache_hit,
       TIMESTAMP_DIFF(end_time, start_time, MILLISECOND) AS ms
FROM `region-europe-west1`.INFORMATION_SCHEMA.JOBS_BY_USER
WHERE query LIKE '%order_items%'          -- a piece of the slow query's text
ORDER BY creation_time DESC
LIMIT 20;
```

## 1 · Was the fast run cached?

**Check:** open the fast run → **Job information** → *Bytes processed*. Or the
`cache_hit` column of the query above.

- **0 B processed, or `cache_hit = true`:** the "fast" run never read the
  table; it returned a stored result. **Nothing is wrong.** The slow run is the
  real speed. Compare against a run with *Use cached results* unticked
  (*More → Query settings*) or `bq query --nouse_cache`. **Stop here.**
- **Bytes above 0, `cache_hit = false`:** the comparison is fair. Go to 2.

Most reports of "it got slower" end here: it was never that fast.

## 2 · Did the bytes processed jump?

**Check:** the slow and fast runs' *Bytes processed*, side by side.

- **Bytes jumped** (several times more for the same question): the query reads
  more data than before. Go to 3.
- **Bytes about the same:** the query reads what it always read; the time went
  elsewhere. Skip to 5.

Do not judge by seconds alone. At our size the run time is noise: Q1 took 588 ms
tuned and 182 ms untuned (jobs `g05_l04_Q1_tuned_20261120_161014`,
`g05_l04_Q1_untuned_20261120_161016`) while reading 24 times less. Bytes and
stage times are the evidence.

## 3 · Did the query lose its partition filter?

**Check:** open the slow run → **Query** (the SQL that ran). Find the filter on
the table's partition column:

| Table | Partition column | Normal one-month read |
|---|---|---|
| `orders` | `order_date` | 369,122 bytes (full table: 15,267,324) |
| `order_items` | `order_date` | a quarter: 1,957,648 bytes (full: 28,423,912) |
| `product` | `synced_on` | one sync: 6,906,451 bytes (all syncs: 27,625,804) |

- **No filter on that column:** every partition is read. Add one. **Stop.**
- **The column is wrapped in something** (`FORMAT_DATE(...)`, `CAST(...)`,
  `EXTRACT(...)`, or compared with a subquery such as
  `= (SELECT MAX(order_date) ...)`): BigQuery cannot work out which partitions
  to skip before reading, so it reads them all. Rewrite with the bare column and
  literal dates: `WHERE order_date BETWEEN '2026-07-01' AND '2026-09-30'`.
  **Stop.**
- **Proof before running it:** a dry run gives the bytes without running or
  billing: `bq ... query --dry_run '<sql>'` (in the console, the estimate at the
  top right of the editor).
- **The filter is fine:** go to 4.

## 4 · Did the table outgrow its layout, or lose its view?

**Check the partitions:**

```sql
SELECT table_name, COUNT(*) AS partitions, CAST(AVG(total_rows) AS INT64) AS avg_rows
FROM `data-engineering-i1.g05_warehouse.INFORMATION_SCHEMA.PARTITIONS`
GROUP BY table_name;
```

Normal on 2026-11-20: `orders` 1,108 partitions of 363 rows on average,
`order_items` 1,108 of 583, `product` 4 of 42,858.

- **Partition count or average size moved a lot** (a partition holds far more
  rows than usual, or rows landed in a `__NULL__` partition because the date
  was missing): the grain no longer suits the table. Report the numbers; it is a
  layout decision (go to "Escalate").
- **Normal:** check the view. Open the slow run → **Job information**, or
  `bq show --format=prettyjson -j <id>` and look for `materializedViewStatistics`.
  Q1 normally reads 1,179,992 bytes because BigQuery answers it from
  `mv_daily_demand` (`"chosen": true`). Without the view it reads 1,957,648.
  - **The view is not chosen** and the fast run used it: the view is stale or
    invalid. Re-running `01_native_tables.sql` invalidates it. Run
    `warehouse/02_materialized_view.sql` again. **Stop.**
  - **Otherwise:** go to 5.

## 5 · Does one stage dominate?

**Check:** open the slow run → **Execution details**. Each stage has a bar for
its time. Find the stage whose time is far above its neighbours. Terminal:
`bq show --format=prettyjson -j <id>`, `queryPlan`, compare `computeMsMax` and
`slotMs` between stages.

- **One stage takes most of the time:** note its name (a join, an aggregate,
  a sort). Go to 6 to see whether it is skew.
- **All stages grew together:** more data is flowing through everything. Go to 7.

## 6 · Is that stage skewed?

**Check:** in that stage's details, compare the **average** and the **maximum**
time of its workers (`computeMsAvg` and `computeMsMax` in `queryPlan`).

- **Max far above average** (several times): one worker got most of the rows,
  usually one key with a huge share of a join or a `GROUP BY` (a `buyer_id` or
  `p_id` that is NULL or a default value on many rows). Find the key:
  `SELECT key, COUNT(*) ... GROUP BY key ORDER BY 2 DESC LIMIT 10`. Filter it out
  or handle it separately. **Stop.**
- **Max close to average:** the stage is evenly slow. Go to 7.

## 7 · Did the data change shape?

**Check:** in **Execution details**, the **records read** and **records
written** of the first and last stages, for the slow and the fast runs of the
same query (`recordsRead`, `recordsWritten` in `queryPlan`).

- **Records in jumped for the same filter:** more rows arrived for those days
  than before. A road into bronze may have resent data: compare
  `COUNT(*)` with `COUNT(DISTINCT order_id)` on the days concerned. Report it to
  whoever owns ingestion. **Stop.**
- **Records out jumped** (far more rows leave a join than enter it): a join key
  is no longer unique, so rows multiply. Typical here: joining `product` without
  `synced_on`, which matches every sync's copy of a product. **Stop.**

## Escalate

Stop and hand over when:

- you reach the end of step 7 with no explanation, or
- the fix means changing a table's partitioning or clustering, or the 50 MiB
  cap in `warehouse/bigqueryrc`, or
- you have spent 30 minutes.

Hand over to the warehouse owner (lesson 4 in the team's ownership list) with:
both job IDs, the step you reached, and what each step showed. Do not raise
the cap to make a query pass: a query that needs more than 50 MiB on these
tables is almost always a missing filter (step 3).
