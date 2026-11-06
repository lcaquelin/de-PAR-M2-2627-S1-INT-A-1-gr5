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