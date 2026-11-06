"""Consume the clickstream topic into bronze.

Version 1: reads the events and checks each one against the JSON Schema of its
schema_version. Nothing is written yet, and nothing is marked as read in
Kafka, so it can be run again and again.
"""

import json
import os

from confluent_kafka import Consumer
from dotenv import load_dotenv
from jsonschema import Draft202012Validator

load_dotenv()

# Square brackets: a missing variable fails immediately and loudly.
BOOTSTRAP_SERVERS = os.environ["KAFKA_BOOTSTRAP_SERVERS"]
TOPIC = os.environ["KAFKA_TOPIC"]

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
                print(f"{where}: REJECTED, {reason}")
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