"""Extract new rows of `orders` from the company database into bronze.

Incremental: reads only orders whose order_id is above the last one landed,
and writes them as Parquet under bronze/extract/orders/dt=YYYY-MM-DD/.

The cursor (the highest order_id already landed) is kept in the bucket, in
_state/extract_orders.json, so any group member can run this script from
their own machine and continue where the last run stopped.

Delivery guarantee: at-least-once. The files are written first and the cursor
saved second; a crash between the two re-reads the same orders next time,
so they may be landed twice, but none is ever lost.

Do not run two copies at the same time: both would read the same cursor and
land the same orders twice.

By-day mode, for the scheduler (L07): when EXTRACT_DAY=YYYY-MM-DD is set,
the script ignores the cursor and lands every order dated that day as one
file with a fixed name, bronze/extract/orders_by_day/dt=<day>/orders.parquet.
Running the same day twice overwrites that one file: the day is replaced,
never added to, and the upload is all or nothing, so a crash leaves the
previous version in place. It has its own folder and deletes nothing, so the
cursor mode's files stay as they arrived (bronze keeps everything). Measured
on 2026-11-23: the load generator never gives a new order an earlier date
than the one before it, so a day that is over does not change any more, and
a rerun of it writes the same rows.

Credentials: the database settings come from .env (never committed); access
to the bucket comes from each member's own Google login
(gcloud auth application-default login). Nothing secret is in this file.
"""

import io
import json
import os
import time
from datetime import date, datetime, timezone

import pandas as pd
import psycopg                     # a driver, not an ORM: you write the SQL
from dotenv import load_dotenv
from google.cloud import storage

load_dotenv()

# Square brackets: a missing variable fails immediately and loudly.
CONNECTION = {
    "host": os.environ["PGHOST"],
    "port": os.environ["PGPORT"],
    "dbname": os.environ["PGDATABASE"],
    "user": os.environ["PGUSER"],
    "password": os.environ["PGPASSWORD"],
}
PROJECT = os.environ["GCP_PROJECT_ID"]
BUCKET = os.environ["GCS_BUCKET"]

STATE_PATH = "_state/extract_orders.json"   # outside bronze/: state, not data
OUT_PREFIX = "bronze/extract/orders"

# %s is filled in by psycopg itself, never by string formatting.
# ">" not ">=": order_id is unique, so the last row read is never read again.
SQL = "SELECT * FROM orders WHERE order_id > %s ORDER BY order_id"

# By-day mode: the day comes from the scheduler (the run's interval), never
# from the clock, so a rerun or a back-fill of a day reads that same day.
EXTRACT_DAY = os.environ.get("EXTRACT_DAY")
SQL_DAY = "SELECT * FROM orders WHERE order_date = %s ORDER BY order_id"
DAY_PREFIX = "bronze/extract/orders_by_day"
DAY_FILE = "orders.parquet"   # one fixed name per day: a rerun overwrites it

# Retry policy for the database connection.
MAX_ATTEMPTS = 5            # give up after the 5th failed attempt
FIRST_DELAY_SECONDS = 2     # wait 2 s, then 4, 8, 16: the delay doubles each time
CONNECT_TIMEOUT_SECONDS = 10  # a host that never answers counts as a failure, not a hang


def connect_with_retry():
    """Open a database connection, retrying with a growing delay, then give up.

    Only connection failures (OperationalError: database down, network cut,
    wrong password) are retried. If the last attempt fails too, the error is
    raised and the script stops. The cursor has not moved, so nothing is lost:
    the next run starts again from the same order_id.
    """
    delay = FIRST_DELAY_SECONDS
    for attempt in range(1, MAX_ATTEMPTS + 1):
        try:
            return psycopg.connect(**CONNECTION, connect_timeout=CONNECT_TIMEOUT_SECONDS)
        except psycopg.OperationalError as error:
            if attempt == MAX_ATTEMPTS:
                print(f"attempt {attempt}/{MAX_ATTEMPTS} failed, giving up")
                raise  # re-raise the same error: the script stops loudly
            print(f"attempt {attempt}/{MAX_ATTEMPTS} failed: {error}")
            print(f"  retrying in {delay} s")
            time.sleep(delay)
            delay = delay * 2  # growing delay: 2, 4, 8, 16


def read_cursor(bucket):
    """The highest order_id already landed, or 0 on the very first run."""
    blob = bucket.blob(STATE_PATH)
    if not blob.exists():
        return 0
    return json.loads(blob.download_as_text())["last_order_id"]


def save_cursor(bucket, last_order_id):
    state = {
        "last_order_id": last_order_id,
        "saved_at": datetime.now(timezone.utc).isoformat(),
    }
    bucket.blob(STATE_PATH).upload_from_string(
        json.dumps(state), content_type="application/json"
    )


def write_parquet(bucket, df):
    """One Parquet file per order day, under dt=YYYY-MM-DD/ (ADR-0002)."""
    # The run's timestamp in the file name, so two runs never overwrite each other.
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%f")
    days = pd.to_datetime(df["order_date"]).dt.strftime("%Y-%m-%d")
    for day, part in df.groupby(days):
        buffer = io.BytesIO()
        part.to_parquet(buffer, index=False, compression="snappy")
        path = f"{OUT_PREFIX}/dt={day}/part-{stamp}.parquet"
        bucket.blob(path).upload_from_string(
            buffer.getvalue(), content_type="application/octet-stream"
        )
        print(f"  wrote {len(part):5d} rows  gs://{BUCKET}/{path}")


def replace_day(bucket, day, df):
    """Write the day's orders to its one file, replacing the previous version.

    The object is uploaded in one request: readers see the old file or the
    new one, never half of one.
    """
    path = f"{DAY_PREFIX}/dt={day}/{DAY_FILE}"
    buffer = io.BytesIO()
    df.to_parquet(buffer, index=False, compression="snappy")
    bucket.blob(path).upload_from_string(
        buffer.getvalue(), content_type="application/octet-stream"
    )
    print(f"  wrote {len(df):5d} rows  gs://{BUCKET}/{path}")


def main_by_day(day):
    bucket = storage.Client(project=PROJECT).bucket(BUCKET)
    print(f"reading orders dated {day}")

    with connect_with_retry() as conn, conn.cursor() as cur:
        cur.execute(SQL_DAY, (day,))
        df = pd.DataFrame(cur.fetchall(), columns=[c.name for c in cur.description])

    if df.empty:
        # Nothing to land: no file is written, an earlier one is left as it is.
        print(f"no orders dated {day}")
        return

    replace_day(bucket, day, df)
    print(f"{len(df)} rows landed for {day}")


def main():
    if EXTRACT_DAY:
        # date.fromisoformat refuses anything that is not YYYY-MM-DD.
        main_by_day(date.fromisoformat(EXTRACT_DAY))
        return

    bucket = storage.Client(project=PROJECT).bucket(BUCKET)
    cursor = read_cursor(bucket)
    print(f"reading orders with order_id > {cursor}")

    with connect_with_retry() as conn, conn.cursor() as cur:
        cur.execute(SQL, (cursor,))
        df = pd.DataFrame(cur.fetchall(), columns=[c.name for c in cur.description])

    if df.empty:
        print("no new orders")
        return

    last = int(df["order_id"].max())
    write_parquet(bucket, df)    # 1. write the files...
    save_cursor(bucket, last)    # 2. ...THEN save the cursor. In that order, on purpose.
    print(f"{len(df)} rows landed, cursor saved at order_id {last}")


if __name__ == "__main__":
    main()