"""Group 5's daily pipeline: land a day of orders, check the sources, build gold.

    extract_orders  >>  source_freshness  >>  dbt_build

Three tasks, each one container from lesson 6, started by the host's Docker.
This file only says what runs and in what order: no data is read here, and no
heavy import, because the scheduler parses it again every few seconds.

How each task is made safe to run twice: docs/orchestration.md and
docs/adr/0007-idempotency.md.
"""

import json
import os
import urllib.request

import pendulum
from airflow.providers.docker.operators.docker import DockerOperator
from airflow.sdk import DAG
from airflow.timetables.interval import CronDataIntervalTimetable
from docker.types import Mount

# ---------------------------------------------------------------------------
# The images. Each tag is the commit the image was built from (ADR-0006), so
# the code a task runs is found from its tag. The ingestion image holds the
# by-day mode of extract_orders.py; until it is pushed to Docker Hub it is
# built on the platform machine:
#     docker build -f ingestion/Dockerfile -t g05-ingestion:<commit> .
# ---------------------------------------------------------------------------
INGESTION_IMAGE = "g05-ingestion:72fc80c"
DBT_IMAGE = "louisec13012/g05-dbt:34c1620"

PROJECT = "data-engineering-i1"
BUCKET = "data-engineering-i1-g05"

# From orchestration/.env through docker-compose. Square brackets: a missing
# value stops the DAG from loading, loudly, rather than failing at 06:00.
GCLOUD_DIR = os.environ["GCLOUD_DIR"]

# The Google login of the platform machine, lent read-only to each container.
# A path on the HOST: the host's Docker starts the containers, so the host
# resolves it. No key file anywhere.
GOOGLE_LOGIN = Mount(
    source=f"{GCLOUD_DIR}/application_default_credentials.json",
    target="/secrets/adc.json",
    type="bind",
    read_only=True,
)
GOOGLE_ENV = {"GOOGLE_APPLICATION_CREDENTIALS": "/secrets/adc.json"}

# Settings every task shares.
CONTAINER = dict(
    mounts=[GOOGLE_LOGIN],
    auto_remove="success",   # a failed container is kept, for `docker logs`
    mount_tmp_dir=False,     # no task needs a scratch folder from the host
)


def alert(context):
    """Called once, when a task has failed for the last time.

    Attached as on_failure_callback, not on_retry_callback: one problem, one
    alert, after the retries are spent. It sends a phone notification through
    ntfy.sh, carrying the task, the day and the error, and no data.
    """
    ti = context["task_instance"]
    day = context["data_interval_start"].to_date_string()
    error = str(context.get("exception") or "no exception recorded")[:300]
    message = f"{ti.task_id} failed for {day} after {ti.try_number} tries.\n{error}"
    print(f"ALERT {ti.dag_id}: {message}", flush=True)

    topic = os.environ.get("NTFY_TOPIC")
    if not topic:
        return
    request = urllib.request.Request(
        f"https://ntfy.sh/{topic}",
        data=message.encode(),
        headers={
            "Title": f"g05 pipeline: {ti.task_id} failed",
            "Priority": "high",
            "Tags": "rotating_light",
        },
    )
    try:
        urllib.request.urlopen(request, timeout=10)
    except OSError as error:
        # The alert must never hide the failure it reports.
        print(f"ALERT not sent to ntfy: {error}", flush=True)


with DAG(
    dag_id="g05_daily",

    # Every day at 06:00 UTC, covering the 24 hours before it. The timetable is
    # explicit: in Airflow 3 a plain cron schedule gives each run an empty
    # interval starting at the run itself (create_cron_data_intervals is
    # False), so the 06:00 run on the 24th would be told "the 24th", a day
    # that has only just begun. With this timetable it is told the 23rd.
    schedule=CronDataIntervalTimetable("0 6 * * *", timezone="UTC"),

    # The first day the load generator produced orders: the left edge of the
    # history this DAG may be asked to back-fill.
    start_date=pendulum.datetime(2026, 9, 15, tz="UTC"),

    # Switching the DAG on must not queue a run for every day since
    # start_date. A back-fill is a deliberate command, never a side effect.
    catchup=False,

    # Two runs at once would race on the same files and tables.
    max_active_runs=1,

    default_args={
        # Three attempts in all. Five minutes apart: longer than what we retry
        # against (a database or Docker restart, a BigQuery hiccup), so the
        # attempts do not all land inside the same outage. The extractor also
        # retries its own connection for about 30 s before giving up.
        "retries": 2,
        "retry_delay": pendulum.duration(minutes=5),
        "execution_timeout": pendulum.duration(minutes=30),
        "on_failure_callback": alert,
    },
    tags=["g05", "l07"],
) as dag:

    # 1. One day of orders from the company database into bronze, as one file
    #    that a rerun of the same day overwrites. The day comes from the run's
    #    interval, never from the clock.
    extract_orders = DockerOperator(
        task_id="extract_orders",
        image=INGESTION_IMAGE,
        command=["extract_orders.py"],
        # The company stack's network: the database is `db`, on its own port.
        network_mode="albert-marketplace_default",
        environment={
            **GOOGLE_ENV,
            "EXTRACT_DAY": "{{ data_interval_start | ds }}",
            "PGHOST": "db",
            "PGPORT": "5432",
            "PGDATABASE": os.environ["PGDATABASE"],
            "PGUSER": os.environ["PGUSER"],
            "GCP_PROJECT_ID": PROJECT,
            "GCS_BUCKET": BUCKET,
        },
        # Passed to the container like the others, but never shown in the UI.
        private_environment={"PGPASSWORD": os.environ["PGPASSWORD"]},
        **CONTAINER,
    )

    # 2. Has the Airbyte road delivered? dbt reads the Airbyte files, synced
    #    by Airbyte's own schedule; the thresholds are in transform/models/
    #    sources.yml. Stale sources stop the run here, before gold is rebuilt
    #    from old data. Writes nothing.
    source_freshness = DockerOperator(
        task_id="source_freshness",
        image=DBT_IMAGE,
        command=["source", "freshness"],
        environment=GOOGLE_ENV,
        **CONTAINER,
    )

    # 3. The quality gate: dbt build tests each model as it is built and skips
    #    everything downstream of a failed test, so a bad row stops before the
    #    marts (a lock, not an alarm). Every model is a view or a table that
    #    dbt replaces whole (CREATE OR REPLACE): rebuilding twice gives the
    #    same result.
    dbt_build = DockerOperator(
        task_id="dbt_build",
        image=DBT_IMAGE,
        command=["build"],
        # One build at a time, across all runs. max_active_runs above does not
        # bind a back-fill, which has its own limit (10 by default): on
        # 2026-11-24 a back-fill of seven days queued seven builds of the same
        # gold tables at once.
        max_active_tis_per_dag=1,
        environment=GOOGLE_ENV,
        **CONTAINER,
    )

    extract_orders >> source_freshness >> dbt_build
