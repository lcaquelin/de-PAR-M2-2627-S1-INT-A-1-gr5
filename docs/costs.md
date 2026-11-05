# Costs

Extended every lesson. By lesson 9 this is the input to the FinOps work.

## Prices

Google Cloud Storage, single region `europe-west1`, flat namespace, in USD.
Read on [cloud.google.com/storage/pricing](https://cloud.google.com/storage/pricing)
on **2026-11-05**.

| Item | Price |
|---|---|
| Standard storage | $0.02 per GiB-month |
| Nearline storage | $0.01 per GiB-month |
| Coldline storage | $0.004 per GiB-month |
| Archive storage | $0.0012 per GiB-month |
| Class A operations (write, list) | $0.005 per 1,000 |
| Class B operations (read) | $0.0004 per 1,000 |

## L02: the bronze bucket

What exists, measured on 2026-11-05 with `gcloud storage du` and
`gcloud storage ls`: **3,312 objects, 154,194,974 bytes (0.1436 GiB)** in
`gs://data-engineering-i1-g05/bronze/`.

| Meter | Quantity | Cost |
|---|---|---|
| Storage, Standard | 0.1436 GiB for a month | $0.0029 per month |
| Writing it once (Class A) | 3,312 uploads | $0.0166, once |
| Reading every object once (Class B) | 3,312 reads | $0.0013 per full read |

Writing bronze once cost about 5.8 times what storing it costs for a month.
At this size the operations meter matters more than the storage meter, and the
object count is set by the partitioning: 1,096 day folders for each of
`orders`, `order_items` and `payment`.

As the lifecycle rule (`infra/lifecycle.json`) moves the data down, the
same 0.1436 GiB costs $0.0014 a month in Nearline (after 30 days), $0.0006 in
Coldline (after 90) and $0.0002 in Archive (after 365). Each colder class
also charges to read data back, and bills a minimum duration.

## If the data were a hundred times larger

About 14.4 GiB: $0.29 a month in Standard. The object count would not change,
because there would still be one file per table per day, so writing it once
would still cost about $0.017. Each daily file would be about a hundred times
bigger, which is closer to the file size the lecture recommends. Storage would
then become the larger meter, and partitioning by day would fit the data
better than it does today.

Not counted yet: BigQuery queries (lesson 4) and anything that runs on a
schedule (lesson 7).
