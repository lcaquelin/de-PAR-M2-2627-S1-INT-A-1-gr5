"""Consume the clickstream topic into bronze.

Reads the clickstream topic and checks every event against the JSON Schema of
its schema_version. Valid events are written as Parquet under
bronze/clickstream/dt=YYYY-MM-DD/. A rejected event is kept in
bronze/_dlq/clickstream/ with the row, the reason and the time, and the
reading goes on.

Delivery guarantee: at-least-once, because Kafka is told that events are read
only after they are written to bronze or to the dead letter queue, so a crash
in between makes the next run read them again: an event can land twice, never
zero times. Duplicates stay in bronze (docs/architecture.md); their event_id
identifies them.

Partition key: the day of event_time, not of emitted_at. event_time is the
shop's day, on the same simulated clock as orders.order_date, which partitions
the orders in bronze (ADR-0002). emitted_at is the real day the event was
sent, which matches no day of the shop. The cost: a day's folder is never
certainly complete, because a late event lands in an old folder. Files are
only ever added, never replaced, so a late event is not lost.

Credentials: Kafka settings and bucket name come from .env (never committed);
access to the bucket comes from each member's own Google login
(gcloud auth application-default login). Nothing secret is in this file.
"""

import io
import json
import os
import time
from datetime import datetime, timezone

import pyarrow as pa
import pyarrow.parquet as pq
from confluent_kafka import Consumer
from dotenv import load_dotenv
from google.cloud import storage
from jsonschema import Draft202012Validator

load_dotenv()

# Square brackets: a missing variable fails immediately and loudly.
BOOTSTRAP_SERVERS = os.environ["KAFKA_BOOTSTRAP_SERVERS"]
TOPIC = os.environ["KAFKA_TOPIC"]
PROJECT = os.environ["GCP_PROJECT_ID"]
BUCKET = os.environ["GCS_BUCKET"]

# Where valid events go, and where rejected events are kept.
OUT_PREFIX = "bronze/clickstream"
DLQ_PREFIX = "bronze/_dlq/clickstream"

# The consumer group: Kafka remembers, for each group, how far it has read.
GROUP_ID = "bronze-clickstream"

# A batch is written when it holds this many events, or is this old.
# Bigger batches make fewer files, but more events to read again after a crash.
BATCH_MAX_EVENTS = 1000
BATCH_MAX_SECONDS = 60

# The schema file sits next to this script, in ingestion/.
INGESTION_DIR = os.path.dirname(os.path.abspath(__file__))

# Which schema file applies to which schema_version. A version that is not
# listed here is rejected: we do not guess the shape of an event.
SCHEMA_FILES = {
    1: "clickstream.schema.json",
}

# Every Parquet file gets these columns, in this order, whatever events it
# holds: a field an event does not have is left empty (null).
EVENT_FIELDS = [
    "schema_version", "event_id", "event_type", "event_time", "emitted_at",
    "session_id", "buyer_id",
    "p_id", "price", "qty",
    "order_id", "payment_method", "amount", "currency", "items",
]


def parquet_schema():
    """The columns of every bronze file: the event's fields as text (ADR-0002:
    types are applied in silver), then where the event sat in Kafka."""
    fields = []
    for name in EVENT_FIELDS:
        fields.append(pa.field(name, pa.string()))
    fields.append(pa.field("_kafka_partition", pa.int64()))
    fields.append(pa.field("_kafka_offset", pa.int64()))
    return pa.schema(fields)


def load_validators():
    """One validator per known schema_version, read from the schema files."""
    validators = {}
    for version, file_name in SCHEMA_FILES.items():
        with open(os.path.join(INGESTION_DIR, file_name), encoding="utf-8") as f:
            schema = json.load(f)
        # The format checker makes "date-time" and "uuid" really checked.
        validators[version] = Draft202012Validator(
            schema, format_checker=Draft202012Validator.FORMAT_CHECKER
        )
    return validators


def partition_day(event):
    """The dt= folder of an event: the day of its event_time, in UTC."""
    moment = datetime.fromisoformat(event["event_time"])
    return moment.astimezone(timezone.utc).strftime("%Y-%m-%d")


def check_event(raw, validators):
    """Check one raw Kafka message.

    Returns (event, None) when the event is valid,
    or (None, reason) when it is not, with the reason in plain words.
    """
    if raw is None:
        return None, "empty message"
    try:
        event = json.loads(raw)
    except ValueError as error:  # not JSON, or not UTF-8 text
        return None, f"not valid JSON: {error}"
    if not isinstance(event, dict):
        return None, "not a JSON object"

    # The event's own schema_version decides which schema applies.
    version = event.get("schema_version")
    if not isinstance(version, int) or version not in validators:
        return None, f"unknown schema_version: {version!r}"

    # Collect every problem, each with where it is in the event (e.g. $.qty).
    problems = []
    for error in validators[version].iter_errors(event):
        problems.append(f"{error.json_path}: {error.message}")
    if problems:
        return None, "; ".join(problems)

    # Last check: we must be able to tell which dt= folder the event goes to.
    try:
        partition_day(event)
    except ValueError:
        return None, f"$.event_time: no day can be read from {event['event_time']!r}"
    return event, None


def to_row(event, message):
    """One bronze row: every field as text, a missing field left empty."""
    row = {}
    for name in EVENT_FIELDS:
        value = event.get(name)
        if value is None:
            row[name] = None
        elif isinstance(value, list):
            row[name] = json.dumps(value)  # items: the order lines, kept as JSON text
        else:
            row[name] = str(value)
    row["_kafka_partition"] = message.partition()
    row["_kafka_offset"] = message.offset()
    return row


def write_to_dlq(bucket, message, reason):
    """Keep a rejected event in the bucket, with the row, the reason and the time.

    One small JSON file per rejected event, named after its Kafka partition and
    offset. If the same event is rejected again (after a restart), the same
    file is overwritten: the dead letter queue never holds it twice.
    """
    raw = message.value()
    if raw is None:
        row = None
    else:
        # Kept as text even if it is not valid UTF-8: broken bytes are replaced.
        row = raw.decode("utf-8", errors="replace")
    record = {
        "row": row,
        "reason": reason,
        "rejected_at": datetime.now(timezone.utc).isoformat(),
        "topic": message.topic(),
        "partition": message.partition(),
        "offset": message.offset(),
    }
    path = f"{DLQ_PREFIX}/p{message.partition()}-o{message.offset()}.json"
    bucket.blob(path).upload_from_string(
        json.dumps(record), content_type="application/json"
    )
    return path


def write_batch(bucket, rows_by_day):
    """Write one Parquet file per day of the batch, under dt=YYYY-MM-DD/."""
    # The write's timestamp in the file name, so no file ever replaces another.
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%f")
    schema = parquet_schema()
    for day, rows in rows_by_day.items():
        table = pa.Table.from_pylist(rows, schema=schema)
        buffer = io.BytesIO()
        pq.write_table(table, buffer, compression="snappy")
        path = f"{OUT_PREFIX}/dt={day}/part-{stamp}.parquet"
        bucket.blob(path).upload_from_string(
            buffer.getvalue(), content_type="application/octet-stream"
        )
        print(f"  wrote {len(rows):5d} events  gs://{BUCKET}/{path}")


def make_consumer():
    """A Kafka consumer in our group, subscribed to the clickstream topic."""
    consumer = Consumer({
        "bootstrap.servers": BOOTSTRAP_SERVERS,
        "group.id": GROUP_ID,
        # The group's very first run starts from the oldest event Kafka still keeps.
        "auto.offset.reset": "earliest",
        # Kafka must not mark events as read on its own: we do it ourselves,
        # in write_and_commit(), only once they are written.
        "enable.auto.commit": False,
    })
    consumer.subscribe([TOPIC])
    return consumer


def write_and_commit(bucket, consumer, rows_by_day):
    """Write the waiting events to bronze, THEN tell Kafka they are read."""
    write_batch(bucket, rows_by_day)     # 1. write the files...
    consumer.commit(asynchronous=False)  # 2. ...THEN move the cursor. In that order, on purpose.


def main():
    validators = load_validators()
    bucket = storage.Client(project=PROJECT).bucket(BUCKET)
    consumer = make_consumer()
    accepted = 0
    rejected = 0

    # The current batch: valid rows grouped by day, and how many messages were
    # read since Kafka's cursor last moved (valid and rejected ones).
    rows_by_day = {}
    pending = 0
    last_write = time.monotonic()

    print(f"reading topic {TOPIC} on {BOOTSTRAP_SERVERS} (Ctrl+C to stop)")
    try:
        while True:
            message = consumer.poll(1.0)  # wait up to 1 s for the next event
            if message is not None and message.error():
                print(f"kafka error: {message.error()}")
            elif message is not None:
                pending = pending + 1
                event, reason = check_event(message.value(), validators)
                if event is None:
                    rejected = rejected + 1
                    path = write_to_dlq(bucket, message, reason)
                    print(f"partition {message.partition()} offset {message.offset()}: REJECTED, {reason}")
                    print(f"  kept in gs://{BUCKET}/{path}")
                else:
                    accepted = accepted + 1
                    day = partition_day(event)
                    if day not in rows_by_day:
                        rows_by_day[day] = []
                    rows_by_day[day].append(to_row(event, message))

            # Is the batch full, or old enough, to be written?
            batch_full = pending >= BATCH_MAX_EVENTS
            batch_old = pending > 0 and time.monotonic() - last_write >= BATCH_MAX_SECONDS
            if batch_full or batch_old:
                write_and_commit(bucket, consumer, rows_by_day)
                print(f"batch done: {pending} messages read, Kafka cursor moved")
                rows_by_day = {}
                pending = 0
                last_write = time.monotonic()
    except KeyboardInterrupt:
        print("stopped by Ctrl+C")
        # Write what is waiting, so the next run does not read it again.
        if pending > 0:
            write_and_commit(bucket, consumer, rows_by_day)
            print(f"last batch done: {pending} messages read, Kafka cursor moved")
    finally:
        consumer.close()  # leave the group cleanly
        print(f"{accepted} events accepted, {rejected} rejected")


if __name__ == "__main__":
    main()