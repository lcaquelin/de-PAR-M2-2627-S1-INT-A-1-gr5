"""Consume the clickstream topic into bronze.

Version 2: reads the events and checks each one against the JSON Schema of its
schema_version. A rejected event is kept in bronze/_dlq/clickstream/ with the
row, the reason and the time, and the reading goes on. Valid events are not
written yet, and nothing is marked as read in Kafka.

Credentials: Kafka settings and bucket name come from .env (never committed);
access to the bucket comes from each member's own Google login
(gcloud auth application-default login). Nothing secret is in this file.
"""

import json
import os
from datetime import datetime, timezone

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

# Where rejected events are kept: the dead letter queue.
DLQ_PREFIX = "bronze/_dlq/clickstream"

# The consumer group: Kafka remembers, for each group, how far it has read.
GROUP_ID = "bronze-clickstream"

# The schema file sits next to this script, in ingestion/.
INGESTION_DIR = os.path.dirname(os.path.abspath(__file__))

# Which schema file applies to which schema_version. A version that is not
# listed here is rejected: we do not guess the shape of an event.
SCHEMA_FILES = {
    1: "clickstream.schema.json",
}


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
    return event, None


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


def make_consumer():
    """A Kafka consumer in our group, subscribed to the clickstream topic."""
    consumer = Consumer({
        "bootstrap.servers": BOOTSTRAP_SERVERS,
        "group.id": GROUP_ID,
        # The group's very first run starts from the oldest event Kafka still keeps.
        "auto.offset.reset": "earliest",
        # Kafka must not mark events as read on its own: we will do it ourselves,
        # later, only once they are safely written to bronze.
        "enable.auto.commit": False,
    })
    consumer.subscribe([TOPIC])
    return consumer


def main():
    validators = load_validators()
    bucket = storage.Client(project=PROJECT).bucket(BUCKET)
    consumer = make_consumer()
    accepted = 0
    rejected = 0
    print(f"reading topic {TOPIC} on {BOOTSTRAP_SERVERS} (Ctrl+C to stop)")
    try:
        while True:
            message = consumer.poll(1.0)  # wait up to 1 s for the next event
            if message is None:
                continue  # nothing arrived during that second: ask again
            if message.error():
                print(f"kafka error: {message.error()}")
                continue

            # Where the event sits in Kafka: its partition and its offset.
            where = f"partition {message.partition()} offset {message.offset()}"
            event, reason = check_event(message.value(), validators)
            if event is None:
                rejected = rejected + 1
                path = write_to_dlq(bucket, message, reason)
                print(f"{where}: REJECTED, {reason}")
                print(f"  kept in gs://{BUCKET}/{path}")
            else:
                accepted = accepted + 1
                print(f"{where}: ok, {event['event_type']}")
    except KeyboardInterrupt:
        print("stopped by Ctrl+C")
    finally:
        consumer.close()  # leave the group cleanly
        print(f"{accepted} events accepted, {rejected} rejected")


if __name__ == "__main__":
    main()