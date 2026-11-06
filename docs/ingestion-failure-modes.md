# Ingestion failure modes

What each road into bronze does when something goes wrong. "Handled" means the
road copes on its own, without anyone touching a keyboard. Test outputs are in
`ingestion/test_runs/`.

| Failure | Handled? | By what | What happens if it occurs |
|---|---|---|---|
| Extractor: new rows | Yes | Cursor `order_id > last landed`, kept in the bucket at `_state/extract_orders.json` | The next run lands them under `bronze/extract/orders/dt=<order_date>/`. The script does not run on its own yet: someone has to launch it |
| Extractor: updates | No | Nothing | The cursor only looks for new `order_id`s, so a changed order is never read again and bronze keeps the old version. The shop's API never updates an order, but the database does: deleting a buyer sets `buyer_id` to NULL (`ON DELETE SET NULL`), and bronze never sees it |
| Extractor: deletes | No | Nothing | A deleted order stays in bronze: nothing tells the extractor. Only CDC would see a delete |
| Extractor: source down | Yes | `connect_with_retry()`: 5 attempts, waiting 2, 4, 8 then 16 s, each attempt timing out after 10 s | If the database comes back during the attempts, the run goes on (`test_B.txt`). If not, the script stops with an error; the cursor has not moved, so the next run starts again from the same `order_id` and nothing is lost (`test-A.txt`) |
| Extractor: malformed row | Yes, by the source | The database's column types, and `NOT NULL` on `order_date` | The database refuses a malformed order before the extractor can read it |
| Extractor: schema change | Partly | `SELECT *` | A new column is read and landed with no code change, so files of different days can have different columns: silver must expect it. A renamed or dropped `order_id` or `order_date` stops the script with an error; nothing lands until the code is fixed, and nothing is lost |
| Extractor: duplicate after a restart | No, accepted | Files written first, cursor saved second (at-least-once) | A crash between the two lands the same orders again on the next run, in a new file. Bronze keeps both copies; silver removes them by `order_id`. Two copies of the script running at once do the same |
| Extractor: credential expires | Partly | The script stops loudly | A changed database password is retried 5 times, in vain, then the script stops. An expired Google login stops it at its first call to the bucket. Nothing is lost, since the cursor has not moved, but nothing lands until a person fixes `.env` or runs `gcloud auth application-default login` again |
| Consumer: new rows | Yes | Kafka keeps the cursor of the group `bronze-clickstream`; events are written in batches of 1000, or every 60 s | New events land under `bronze/clickstream/dt=<event_time day>/` within about a minute. An event late for its day adds a file to an older folder, so a day's folder is never certainly complete: in `test-D-consumer.txt`, 6 events were added to `dt=2026-09-15` after it was first written. Once started the consumer runs on its own, but someone has to start it |
| Consumer: updates | Not applicable | Nothing | An event records something that happened and is never changed. A correction would arrive as a new event |
| Consumer: deletes | No | Nothing | Kafka itself deletes events after a week, or beyond 256 MB per partition. If the consumer stays stopped longer than that, the events it had not read yet are deleted before it reads them: they are lost, and nothing warns |
| Consumer: source down | Partly, not tested | The Kafka client reconnects on its own | While Kafka is down the consumer receives nothing and keeps waiting; it should resume where its cursor stands once Kafka is back. If Kafka goes down just as a batch is written, moving the cursor fails and the script stops: that batch is written again on the next run (duplicates, no loss) |
| Consumer: malformed row | Yes | JSON Schema check in `check_event()`, then the dead letter queue | The event is kept in `bronze/_dlq/clickstream/p<partition>-o<offset>.json` with the row, the reason and the time, and the reading goes on (`test-C_dlq.txt`). Rejected again after a restart, it overwrites the same file instead of adding a copy |
| Consumer: schema change | Partly | `schema_version` picks the schema; the schema refuses unknown fields (`additionalProperties: false`) | A new `schema_version`, a new field or a missing field sends the event to the dead letter queue: nothing enters bronze unchecked, and nothing is lost. But every event of the new shape goes there until the schema is updated, and nothing replays the dead letter queue into bronze afterwards: that is not handled |
| Consumer: duplicate after a restart | No, accepted | Files written first, Kafka cursor moved second (at-least-once) | A crash between the two writes the batch again on the next run, up to 1000 events, in new files. Bronze keeps both copies; silver removes them by `event_id`, and `_kafka_partition` with `_kafka_offset` also identify a copy. After a clean stop nothing is read twice (`test-D-consumer.txt`, second run) |
| Consumer: credential expires | Partly | The script stops loudly | Kafka has no credential here: it runs locally, without authentication. An expired Google login makes the next write to the bucket fail, and the script stops before moving Kafka's cursor: after `gcloud auth application-default login` the batch is read again, so nothing is lost as long as this happens within Kafka's week of retention |
| Connector: new rows | Yes, not tested | Airbyte, Incremental Append, cursor on each table's id column, a sync every 24 h | Each sync appends the rows whose id is at or above the last one synced, under `bronze/airbyte/public/<table>/`. It runs with no one at the keyboard, but only while Louise's machine and Airbyte are running, and the first full sync never completed there (not enough memory and CPU) |
| Connector: updates | No | Nothing | An id does not change when a row is updated, so the change is never synced (Airbyte docs, known limitations of Incremental Append). `product.price` and stock are changed in place (`docs/data-flows.md`, flow 4), so bronze keeps the values of the day each product was first synced |
| Connector: deletes | No | Nothing | Incremental Append never sees a deleted row, which stays in bronze. Only the CDC mode carries deletes |
| Connector: source down | Partly, not tested | The sync fails and Airbyte shows it as failed; the next sync starts from the last cursor Airbyte saved | Nothing is lost, but nothing arrives until the next sync, up to 24 h later, unless someone starts one by hand |
| Connector: malformed row | Yes, by the source | The database's column types | As for the extractor, the database refuses a malformed row before Airbyte can read it |
| Connector: schema change | Partly, not tested | Connection set to "Propagate field changes only" | A new or removed column is applied to the stream on its own, but a new table is not synced until someone adds it. The danger: a new secret column added at the source, next to `pwd` or `card_no`, would be propagated and land in bronze without anyone choosing it |
| Connector: duplicate after a restart | No, accepted | Airbyte's cursor is inclusive (`>=`): at-least-once by design | The last row of each table is sent again at every sync, even when nothing changed, and a retried sync can resend more. Bronze keeps the copies, each with its own `_airbyte_raw_id`; silver removes them by the table's primary key |
| Connector: credential expires | Partly, not tested | The sync fails and Airbyte shows it as failed | The HMAC key never expires on its own (see below). It stops working if it is deactivated or if Louise's account loses access to the bucket; a changed database password breaks the source the same way. Nothing is lost, but nothing arrives until someone fixes the connection, and no one is alerted unless they open Airbyte |


## Where the credentials live

| Credential | Used by | Where it lives | Who can read it |
|---|---|---|---|
| PostgreSQL user and password | Extractor | `.env` on each member's own machine, copied from `.env.example`, which holds names, not values | The member whose machine it is. The local database uses the public defaults of albert-marketplace (`postgres` / `postgres`), so this password protects nothing beyond that machine |
| PostgreSQL user and password | Connector | The source settings of Airbyte, on Louise's machine | Anyone who can open Airbyte on that machine |
| Google login (Application Default Credentials) | Extractor, consumer | Each member's own login, created by `gcloud auth application-default login` and stored in their user profile (`%APPDATA%\gcloud\application_default_credentials.json` on Windows) | Only that member. It carries that member's own rights on the bucket, nothing more |
| HMAC key (access ID and secret) | Connector, to write into the bucket | The destination settings of Airbyte, on Louise's machine | Anyone who can open Airbyte on that machine. It acts with Louise's own rights on the bucket |
| None | Consumer, reading Kafka | The local Kafka broker has no authentication | Anyone who can reach port 9092 of the machine: Docker publishes it on every network interface, so possibly anyone on the same network |

No secret store is used: every credential lives on one member's machine.

**None of them is in the repository.** `.gitignore` blocks `.env` and key files. On 2026-11-06, a search of the branch `l03/three-roads-into-bronze` for passwords, private keys and HMAC access IDs found nothing.

## Long-lived key to revoke

The connector writes to the bucket with an HMAC key created on Louise's own Google account, because students cannot create service accounts. Unlike a login, it never expires: it stays valid until someone deletes it.

There is no command for it: `gcloud storage hmac` only manages the keys of service accounts. A user account's key is deleted in the console:

1. Logged in as Louise, open the Interoperability tab of the Cloud Storage settings of the group's project: <https://console.cloud.google.com/storage/settings;tab=interoperability>
2. In the section listing the access keys of your user account, delete the key used by Airbyte.

A deleted key is invalid at once and cannot be recovered (Google Cloud documentation, "HMAC keys"). When to do it: as soon as the connector is no longer used, at the latest at the end of the course, and at once if the secret may have leaked.