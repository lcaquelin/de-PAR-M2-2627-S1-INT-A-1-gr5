# Orchestration

The pipeline runs without a person: one Airflow DAG, `g05_daily`
(`orchestration/dags/g05_daily.py`), on the platform machine, every day at
06:00 UTC. Every figure below comes from a run between 2026-11-23 and
2026-11-24, with the run ID, the job ID or the log it was read from.

```
extract_orders  >>  source_freshness  >>  dbt_build
```

| Task | Image | Does |
|---|---|---|
| `extract_orders` | `g05-ingestion:72fc80c` (built on the platform machine, see below) | Lands one day of orders from the company database into bronze, as one file |
| `source_freshness` | `louisec13012/g05-dbt:34c1620` | Checks that Airbyte has delivered: `dbt source freshness`, thresholds in `transform/models/sources.yml` |
| `dbt_build` | `louisec13012/g05-dbt:34c1620` | Builds silver and gold and runs the 51 tests: the quality gate |

Airflow 3.3.2 runs from its own quick-start compose file (`orchestration/`,
setup in `orchestration/README.md`), and each task asks the host's Docker to
start one of the lesson 6 images. The clickstream consumer stays outside the
DAG: it is a stream that never stops, not a daily batch (launchd keeps it
running).

## The day each run covers

Each task is told its day by the run, never by the clock: the DAG passes
`EXTRACT_DAY={{ data_interval_start | ds }}` to the extractor.

Two Airflow 3 behaviours decided how:

- **A plain cron schedule gives an empty interval.** With
  `create_cron_data_intervals = False` (the default, read from the container on
  2026-11-23), the run at 06:00 on the 24th would start *and end* at 06:00 on
  the 24th, and be told the 24th, a day that has just begun. The DAG therefore
  sets `CronDataIntervalTimetable("0 6 * * *")`: the run at 06:00 on the 24th
  covers 06:00 on the 23rd to 06:00 on the 24th, and is told **the 23rd**.
- **A manual trigger ignores the logical date for the interval.** On
  2026-11-24, `airflow dags trigger --logical-date 2026-09-29T06:00` created a
  run whose interval was 2026-11-23 to 2026-11-24, computed from the moment of
  the trigger. To run a past day, use a back-fill (below).

The data lives on the load generator's own calendar (orders dated 2023-09-15
to 2026-09-30 on 2026-11-24), not on today's. A scheduled run on a real date
finds no orders and lands nothing, which is not an error: the first scheduled
run (below) printed `no orders dated 2026-11-23` and succeeded.

## Every writing task, and why running it twice is safe

The decision behind this table, with the options rejected:
[ADR-0007](adr/0007-idempotency.md).

| Task | What it writes | Why running it twice is safe |
|---|---|---|
| `extract_orders` | `gs://data-engineering-i1-g05/bronze/extract/orders_by_day/dt=<day>/orders.parquet` | **One fixed object name per day, overwritten.** A rerun replaces the object in one request: readers see the old file or the new, never half, never two. A finished day no longer changes in the source (0 of 2,960 generator orders dated earlier than the one before, 2026-11-23), so a rerun writes the same rows |
| `source_freshness` | Nothing outside its container | Reads `_airbyte_extracted_at` only |
| `dbt_build` | 10 views in `g05_silver`, 4 tables in `g05_gold` | **`CREATE OR REPLACE`**: views and tables are replaced whole from all of bronze (ADR-0005), never appended to |

And around the tasks: `max_active_runs=1` (no two scheduled runs at once),
`max_active_tis_per_dag=1` on `dbt_build` (no two builds at once, back-fills
included), `catchup=False` (switching the DAG on queues one run, not one per
day since `start_date`).

**Measured.** 2026-09-20 extracted twice by hand on 2026-11-23, then twice more
by the back-fill on 2026-11-24: each time 254 rows, one object in the folder,
and the same MD5 (`RL0jEFsXkr4tuFLEXbPNJg==`, 13,581 bytes).

**Not idempotent, and not in the DAG:** the extractor's cursor mode and the
clickstream consumer, both at-least-once by design (ADR-0003). Silver removes
their duplicates by key.

## Retries, and the alert

Every task: **2 retries, 5 minutes apart**, 30 minutes at most per attempt.
Five minutes is longer than what we retry against: a database or Docker
restart, a BigQuery hiccup. The extractor also retries its own connection for
about 30 seconds (2, 4, 8, 16 s) before failing.

The alert is an `on_failure_callback`: it fires **once, after the last
attempt**, never on a retry. It posts to an ntfy.sh channel, a push
notification on the phone of whoever is on call. The channel name is in
`orchestration/.env`, out of git: anyone who knows it can read it, so the
message carries the task, the day and the error, and no data.

- **Who sees it:** the on-call member, today Dhia, subscribed in the ntfy app.
- **What they do:** open `docs/runbooks/failed-run.md` and follow it.

**Seen to fire, 2026-11-23.** Airbyte had been stopped for more than 50 hours
(the orders threshold), so `source_freshness` failed with
`ERROR STALE freshness of bronze.airbyte_orders` at 21:28, 21:33 and 21:38 UTC,
and `dbt_build` did not run. One notification arrived, at 21:38:44 UTC:

```text
g05 pipeline: source_freshness failed
source_freshness failed for 2026-09-20 after 3 tries.
Docker container failed: {'StatusCode': 1}
```

**Received.** On 2026-11-25, Dhia's phone showed the eight notifications sent
on 2026-11-24, from 22:45 to 23:07 UTC: the gate drill's, then one per
back-fill run (below).

## Runs

| Run | Kind | Day covered | Result |
|---|---|---|---|
| `manual__2026-11-24T21:10:58` | manual | 2026-09-27 | success: 258 rows landed (the database's count for that day), 7 of 7 sources fresh, `PASS=64 WARN=1 ERROR=0` |
| `scheduled__2026-11-24T06:00:00` | **scheduled**, created by Airflow when the DAG was switched on at 21:30 UTC | 2026-11-23 | success: `no orders dated 2026-11-23`, sources fresh, `PASS=64 WARN=1 ERROR=0`, 21:30:34 to 21:32:14 UTC |

The one warning is known since lesson 5: six products have no name in the
source, and that test warns rather than fails. Once the DAG ran from the
schedule, the launchd job that ran the extractor at 06:00 since lesson 3 was
unloaded (its file is kept: `launchctl load` restores it), so one scheduler
extracts, not two.

## The quality gate, fired

The gate is `dbt build`, not `dbt run` then `dbt test`: build tests each model
right after building it and skips everything downstream of a failure, so a bad
row stops before the marts. A test at the end of the pipeline (`dbt_run >>
dbt_test`, as in the course's demo DAG) is an alarm: the marts are already
rebuilt when it fails. Ours is a lock from the start, so the drill had one
state to record, not two.

**Announce a drill in the group channel before and after:** the poison row is
in shared bronze, where every member's work reads it.

**The poison row**, designed against `dbt_utils.accepted_range` (quantity ≥ 1)
on `stg_order_items`: a line of order 225922 (France, 2026-09-28) for product
`B081G86V1K`, quantity **−50**, written at 21:38 UTC on 2026-11-24 as
`bronze/airbyte/order_items/zz_l07_firedrill_poison.parquet`, with the schema
of the connector's own files. Seen in bronze and in silver as `quantity = -50`
(jobs `g05_l07_firedrill_seen_bronze_…`, `g05_l07_firedrill_seen_silver_…`).

**The prediction:** with a lock, gold keeps 1,533 units on 2026-09-28; with an
alarm it would show 1,483, and −38 for that product.

**The run**, `firedrill_lock_2026-09-28`:

| Attempt | Result |
|---|---|
| 1 (ended 21:42:51 UTC) and 2 (21:51:58 UTC) | `FAIL 1 dbt_utils_accepted_range_stg_order_items_quantity__1` ("Got 1 result"), `Done. PASS=43 WARN=1 ERROR=1 SKIP=20`: the 20 models and tests downstream skipped |
| 3 | Never ran: Docker ran out of memory, a worker process was killed (`signal 9 (SIGKILL)`, 22:26 UTC), and the queued attempt was marked failed (`Task requeue attempts exceeded max`, 22:44:43 UTC) |

The run went red, and the alert arrived at 22:45:36 UTC:
`dbt_build failed for 2026-11-23 after 3 tries. / no exception recorded`. The
day in it is the run's interval, not the poisoned day: the run was a manual
trigger (see "The day each run covers").

**What reached the marts: nothing.**

| In gold | Before (job) | After (job) |
|---|---|---|
| 2026-09-28: rows, units | 473, 1,533 (`g05_l07_firedrill_baseline_…`) | 473, 1,533 (`g05_l07_firedrill_after_gold_day_…`) |
| `B081G86V1K`, France, 2026-09-28 | 12 units, 1 order (`g05_l07_firedrill_pick_…`) | 12 units, 1 order (`…_after_gold_product_…`) |
| The poison line in `fct_order_items` | none | 0 rows (`…_after_gold_line_…`) |
| Quantities below 1 in `fct_order_items` | none | 0 rows (`…_after_gold_negative_…`) |
| `fct_daily_demand` last modified | 21:32:08 UTC (the scheduled run) | 21:32:08 UTC: not rewritten by the drill |

The poison file was then deleted, and silver held 0 rows with a quantity below
1 (`g05_l07_firedrill_cleaned_…`).

**What the drill taught, now in the runbook and the compose file:** the
attempt that never ran was a memory failure, not a test. The worker ran 16
task slots by default and the triggerer, with no deferrable task to run, grew
to 5.1 GiB and 555 % CPU. The worker now has 2 slots and the triggerer is off
by default (`orchestration/docker-compose.override.yaml`): Airflow went from
over 6 GiB to about 1.2 GiB.

## The back-fill

**Range:** 2026-09-15 to 2026-09-21, the load generator's first seven days,
long finished.

**Prediction, written at 21:56 UTC on 2026-11-24, before any run:** one file
per day in `orders_by_day`, holding the database's count for that day.

| Day | 15 | 16 | 17 | 18 | 19 | 20 | 21 | Total |
|---|---|---|---|---|---|---|---|---|
| Predicted rows | 281 | 236 | 239 | 258 | 237 | 254 | 255 | 1,760 |

Before: `orders_by_day` held two days, 2026-09-20 (from the by-hand test) and
2026-09-27.

**The dry runs, and what they caught.** The first, `--from-date 2026-09-15
--to-date 2026-09-21`, listed six runs, not seven: a run at `<day> 06:00`
covers `<day>`, and `--to-date 2026-09-21` stops before the run for the 21st.
With `--to-date 2026-09-21T06:00:00+00:00` the 21st was still missing: a run
with that logical date already existed (the failed test of 2026-11-23), and a
back-fill skips existing runs. With `--reprocess-behavior failed` the list was
complete:

```bash
airflow backfill create --dag-id g05_daily --from-date 2026-09-15 \
  --to-date 2026-09-21T06:00:00+00:00 --reprocess-behavior failed
```

**Actual** (files read back from the bucket):

| Day | 15 | 16 | 17 | 18 | 19 | 20 | 21 | Total |
|---|---|---|---|---|---|---|---|---|
| Predicted | 281 | 236 | 239 | 258 | 237 | 254 | 255 | 1,760 |
| Landed | 281 | 236 | 239 | 258 | 237 | 254 | **0** | **1,505** |

Six days exactly as predicted, each file holding only its own date. **The 21st
is missing, and the 20th was extracted twice.** The run re-processed for the
21st was the old failed test, and a re-processed run keeps the interval it was
created with: that test had been created for the 20th
(`reading orders dated 2026-09-20` in its log). The dry run listed its logical
date, not its interval. The second extract of the 20th gave the same MD5 as
the first: the rerun was harmless, which is what the mechanism is for.

**What the back-fill also showed:**

- **A back-fill does not obey `max_active_runs`.** It has its own limit (ten
  runs by default): all seven runs were `running` at once and their builds
  queued side by side. `dbt_build` now sets `max_active_tis_per_dag=1`, and the
  runbook's back-fill command passes `--max-active-runs 1`.
- **All seven builds failed, on `int_orders_without_twins`:** *"Trying to
  create view … but it currently exists as a table."* At 21:59 UTC a dbt build
  run from a lesson 9 branch had made it a table in `g05_silver`
  (`INFORMATION_SCHEMA.JOBS_BY_PROJECT`, job `g05_l07_who_changed_twins_…`),
  while `main`, and so the scheduled image, still builds it as a view. Gold was
  not touched: it stayed as the scheduled run of 21:32 left it.

## Known limits

- **One cause, one alert per day.** The alert is per failed task, and a
  back-fill makes one run per day: on 2026-11-24 the seven back-fill builds
  failed on the same table and sent seven notifications in three minutes
  (23:04 to 23:07 UTC). Back-fill one day first, then the rest of the range.

- **Development and the schedule share the same datasets.** A member's dbt run
  writes to `g05_silver` and `g05_gold`, where the scheduled build writes
  (above). Each member should build into their own dataset (a dbt target of
  their own), and only the scheduler into the shared ones.
- **One laptop.** Airflow runs only while the platform machine is on and
  Docker is running; Airflow, Airbyte and the company stack together ran it
  out of memory once. With `catchup=False`, a day missed while it was off is
  caught up by the next run only for the latest day; older ones need a
  back-fill.
- **The ingestion image is not on Docker Hub yet.** `g05-ingestion:72fc80c`
  holds the by-day mode and is built on the platform machine
  (`docker build -f ingestion/Dockerfile -t g05-ingestion:<commit> .`), until
  it is pushed under ADR-0006's rules.
