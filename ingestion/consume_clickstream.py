"""Consume the clickstream topic into bronze.

Version 0: reads the events and prints them. Nothing is written yet, and
nothing is marked as read in Kafka, so it can be run again and again.
"""

import os

from confluent_kafka import Consumer
from dotenv import load_dotenv

load_dotenv()

# Square brackets: a missing variable fails immediately and loudly.
BOOTSTRAP_SERVERS = os.environ["KAFKA_BOOTSTRAP_SERVERS"]
TOPIC = os.environ["KAFKA_TOPIC"]

# The consumer group: Kafka remembers, for each group, how far it has read.
GROUP_ID = "bronze-clickstream"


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
    consumer = make_consumer()
    print(f"reading topic {TOPIC} on {BOOTSTRAP_SERVERS} (Ctrl+C to stop)")
    try:
        while True:
            message = consumer.poll(1.0)  # wait up to 1 s for the next event
            if message is None:
                continue  # nothing arrived during that second: ask again
            if message.error():
                print(f"kafka error: {message.error()}")
                continue
            text = message.value().decode("utf-8")
            # Where the event sits in Kafka: its partition, and its offset (its
            # position number inside that partition).
            print(f"partition {message.partition()} offset {message.offset()}: {text[:90]}")
    except KeyboardInterrupt:
        print("stopped by Ctrl+C")
    finally:
        consumer.close()  # leave the group cleanly


if __name__ == "__main__":
    main()