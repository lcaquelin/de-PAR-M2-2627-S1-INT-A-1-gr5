# Runbook: the daily pipeline failed

For whoever is on call and did not build this. The pipeline is one Airflow DAG,
`g05_daily` (`orchestration/dags/g05_daily.py`), running on the platform
machine (Dhia's Mac) every day at 06:00 UTC:

```
extract_orders  >>  source_freshness  >>  dbt_build
```

Work down the five questions in order.

## 1 · How do I know something is wrong?

**A phone notification from ntfy**, titled `g05 pipeline: <task> failed`, with
a body like:

```text
source_freshness failed for 2026-09-20 after 3 tries.
Docker container failed: {'StatusCode': 1}
```

It is sent **once per task, after its third and last attempt** (two retries,
five minutes apart), never on a retry. If you got one, the task has already
been retried twice. The channel is the `NTFY_TOPIC` in `orchestration/.env`;
the on-call person (today: Dhia) subscribes to it in the ntfy app.

**No notification does not mean all is well.** If Docker or Airflow is down,
nothing runs and nothing fails, so nothing is sent. Check the UI if no run
appears for a day (step 2).

## 2 · What do I look at first?

1. Open Airflow: http://localhost:8080 (`airflow` / `airflow`), DAG
   `g05_daily`, **Grid** view. The red square is the failed task of the failed
   run. Note the run's **data interval**: that is the day it covered.
2. Click the red square, then **Logs**. Read the last attempt. The lines that
   matter come from the container, after `docker.py`.
3. Terminal, from `orchestration/`:

   ```bash
   docker compose ps --format '{{.Service}} {{.Status}}'   # all (healthy)?
   docker ps --format '{{.Names}} {{.Status}}' | grep albert-marketplace   # db, kafka, api up?
   ```

   A failed container is kept (`auto_remove="success"`): `docker ps -a`, then
   `docker logs <id>` shows its whole output.

## 3 · The four things that broke during our week

| What you see in the log | What it is | What to do |
|---|---|---|
| `403 ... The billing account for the owning project is disabled in state absent` | The Google login lost its quota project, after a new `gcloud auth application-default login` | `gcloud auth application-default set-quota-project data-engineering-i1`, then re-run (step 4) |
| `source_freshness`: `ERROR STALE freshness of bronze.airbyte_orders` | Airbyte has not delivered for more than 50 hours (thresholds: `transform/models/sources.yml`). Seen on 2026-11-23 when Airbyte was stopped | Start Airbyte (`docker start airbyte-abctl-control-plane`), open http://localhost:8000, connection `postgres-to-bronze-airbyte`, **Sync now**, wait for *Succeeded*, then re-run |
| `dbt_build`: `FAIL 1 dbt_utils_accepted_range_stg_order_items_quantity` (or any `FAIL` / `ERROR` test) | A bad row reached bronze. dbt stopped before the marts: gold still holds the last good build | Find the row (the test's name says the model and column), tell the owner of the road it came from. Do **not** re-run until bronze is fixed: it would fail the same way |
| A task stuck in **queued**, then `Task requeue attempts exceeded max; marking failed`; worker log `signal 9 (SIGKILL)` | Docker ran out of memory. Seen on 2026-11-24 with Airbyte, the company stack and Airflow together | Stop what is not needed (Airbyte once it has synced, other projects' containers), check `docker stats`, then re-run |

An image tag that no longer exists shows as `pull access denied` or
`manifest unknown`: the DAG names its images at the top of
`orchestration/dags/g05_daily.py`, and the ingestion image is built locally on
the platform machine until it is pushed (ADR-0006).

## 4 · Is it safe to just re-run it?

**Yes, for every task, once the cause is fixed.** Each task replaces what it
writes and never adds to it (ADR-0007):

| Task | Re-running it |
|---|---|
| `extract_orders` | Overwrites `bronze/extract/orders_by_day/dt=<day>/orders.parquet` with the same rows: same file, same MD5 |
| `source_freshness` | Writes nothing |
| `dbt_build` | Replaces the views and tables whole, from all of bronze |

**How to re-run, and the trap:**

- **The failed run itself:** in the Grid view, select the failed task, then
  **Clear** (with *Downstream*). It re-runs with the day it already had.
- **A past day that never ran, or a range of days:** use a back-fill, from
  `orchestration/`, and **always look at the dry run first**:

  ```bash
  docker compose exec airflow-scheduler airflow backfill create --dag-id g05_daily \
    --from-date 2026-09-15 --to-date 2026-09-21T06:00:00+00:00 \
    --max-active-runs 1 --dry-run
  ```

  Each line is one run; the run at `<day> 06:00` covers `<day>`. Then run it
  without `--dry-run`.
- **Not the Trigger button for a past day.** A manual trigger covers the day
  before *now*, whatever logical date you give it: on 2026-11-24, a trigger
  with logical date 2026-09-29 extracted 2026-11-23.
- **Not `--reprocess-behavior` on old test runs:** a run re-processed keeps the
  day it was created with, so it can extract another day than its date
  suggests (`docs/orchestration.md`, back-fill).

## 5 · Who do I tell, and when do I stop?

- **Tell the group channel** for any failure that reaches step 3, with the run,
  the task, and the first error line. For a bad row or a failing model, also
  tell whoever last changed the file concerned (`git log -1 -- <file>`).
- **Stop and hand over** when:
  - the same task fails again after one re-run with the cause fixed;
  - a fix would mean editing a model, a test, or the DAG: that is a pull
    request, not an on-call action;
  - you have spent 30 minutes.

  Hand over with the run ID, the task, the last log lines, and what you tried.
