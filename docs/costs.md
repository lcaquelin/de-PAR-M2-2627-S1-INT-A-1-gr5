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

BigQuery, `europe-west1`, on demand: **$7.50 per TiB read**, the first TiB each
month free, at least 10 MiB billed per query. Read on Google's BigQuery pricing
page on **2026-11-20** ([ADR-0004](adr/0004-warehouse-pricing.md)), and read
again, unchanged, on **2026-11-24**. The 10 MiB minimum applies per query and
per table the query references.

BigQuery storage, `europe-west1`, read on the same page on **2026-11-24**. The
page prices it per GiB-hour; per month = × 730 hours:

| Item | Price on the page | Per GiB-month |
|---|---|---|
| Active logical storage (changed in the last 90 days) | $0.000027397 per GiB-hour | $0.020 |
| Long-term logical storage (unchanged for 90 days, per partition) | $0.000013699 per GiB-hour | $0.010 |

The first 10 GiB stored each month are free.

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

---

# L09: attributable, and one saving measured

## 1 · The label convention

Every resource declared in `infra/terraform/` carries three labels. Two are set
once, in the provider's `default_labels` (`providers.tf`), so a resource added
later carries them without anyone remembering; the third is set per resource
(`main.tf`).

| Key | Values | Why it exists |
|---|---|---|
| `group` | `g05` | The class shares one project and one bill. This is the only key that splits our spend from the other groups'. `g05_bronze` already carried `group` before lesson 9, so the convention keeps that name instead of adding a second key for the same meaning: two names would split the group in two in a `GROUP BY`. |
| `layer` | `bronze`, `warehouse`, `silver`, `gold` | The question we will be asked inside the group is which stage costs what: landing, the lesson 4 working set, or what dbt builds. The layer is also what decides the fix (lifecycle rules for bronze, partitioning for the warehouse, materialisation for silver and gold). |
| `managed_by` | `terraform` | Separates what is declared, and so labelled, from what was made by hand or by dbt. A resource in the bill without it is one the convention does not reach. |

**Three keys, not four.** We considered and left out:

- **`owner`.** Four people share five resources; whichever name we wrote would
  be wrong for most of the spend, and would go stale the first time somebody
  else runs `dbt build`. The person who answers for the bill is the one the
  budget alert names (section 3), not a label.
- **`environment`.** There is one environment. A key with a single value
  attributes nothing.
- **`pipeline`, `lesson`.** The lesson in which a resource was made says
  nothing about who pays for it now.

The bronze bucket still carries the four labels it was given by hand in lesson
2 (`team`, `environment`, `lesson`, `pipeline`). They are kept as they were,
outside the convention: cost reports group by `group`, never by `team`.

**Applied through Terraform, never the console**: `terraform apply` on
**2026-11-24 at 21:35:42 UTC**, `0 added, 5 changed, 0 destroyed`; the next
`plan` printed `No changes`, and `bq show` and `gcloud storage buckets
describe` returned the labels on all five resources.

**Labels apply only from the moment they are set, and never backwards.** Every
billing row before 2026-11-24 21:35 UTC carries none of these labels, and
adding them did not rewrite those rows.

**What is already unattributable, and will stay so:**

- **Everything spent before the apply**, which is everything up to lesson 9.
- **Every BigQuery query.** Analysis is billed to the job, not to the dataset
  it reads: the labels on our datasets do not reach the query lines of the bill.
  That is our largest cost (section 4). Only labels on the jobs themselves would
  attribute it, and nothing sets them (dbt could, through `query-comment` job
  labels; we have not done it).
- **Tables and views.** A dataset's labels do not pass to the tables inside it,
  and the tables are made by dbt and by `warehouse/*.sql`, not by Terraform.
- **The state bucket** `data-engineering-i1-g05-tfstate`. Made by hand before
  Terraform could exist (ADR-0008), outside the code, and without labels.
- **The project.** `data-engineering-i1` is shared by the whole class, so the
  project line of the bill says nothing about which group spent.

## 2 · The budget alert

**Not created yet.** Checked on 2026-11-24 with the account
lcaquelin@albertschool.com: we have no role on the billing account
(`billingAccounts/0192F3-70E18D-2F5B30`), the Billing Budgets API is not enabled
in the project and we cannot enable it, and we cannot create a notification
channel. We have asked the teaching team either for `roles/billing.costsManager`
or to create the budget for us.

What we asked for: a monthly budget on the project, filtered on the label
`group = g05`, with thresholds at 50 %, 90 % and 100 %, sent by email to
**Louise Caquelin**, a person and not a shared inbox.

**The budget does not stop anything: it sends an email when a threshold is
crossed, and does not stop a query, a job or a charge, not at 100 % and not at
any amount above it.** What refuses is elsewhere: `maximum_bytes_billed`
refuses a query (50 MiB, [warehouse-tuning.md](warehouse-tuning.md)), a quota
refuses an API call, and disabling billing stops the whole project.

## 3 · Our largest cost, its SKU and its shape

**Source.** There is no billing export for the project, and we have no access to
the billing account, so this is **not the billing view**. It is BigQuery's own
job history, `region-europe-west1.INFORMATION_SCHEMA.JOBS_BY_PROJECT`: every
query job that read or wrote a `g05_*` dataset from 2026-10-01 to 2026-11-24.
Like the billing export, it **has no row for a day on which nothing ran**.

**The bill is zero.** 8.82 GiB read is inside the free TiB each month, so the
money is $0.00; everything below is in units, converted at $7.50 per TiB.

| SKU | Driver | Measured | At list price |
|---|---|---|---|
| **BigQuery Analysis** (on demand, europe-west1) | bytes scanned | **8.82 GiB** billed, 2026-10-01 to 2026-11-24 | $0.065 |
| Cloud Storage, Standard (europe-west1) | bytes kept | 0.7725 GiB in the bucket (2026-11-24) | $0.015 a month |
| BigQuery Active logical storage | bytes kept | 0.41 GiB in `g05_warehouse`, `g05_silver` and `g05_gold` | $0.008 a month, inside the 10 GiB free |

**The largest cost is BigQuery Analysis**, and inside it, the **dbt tests**:

| What ran | Jobs | GiB billed | Share |
|---|---|---|---|
| dbt tests (`SELECT`) | 536 | 6.06 | 69 % |
| dbt models (`CREATE TABLE AS SELECT`, views cost 0) | 59 | 1.26 | 14 % |
| Queries by hand (`SELECT`, `CREATE TABLE`, `CALL`) | 103 | 1.50 | 17 % |

**The shape, by day** (GiB billed):

| Day | Jobs | GiB | $ at list price |
|---|---|---|---|
| 2026-11-05 | 6 | 0.04 | 0.0003 |
| 2026-11-19 | 49 | 0.32 | 0.0023 |
| 2026-11-20 | 192 | 1.96 | 0.0143 |
| **2026-11-22** | **485** | **5.51** | **0.0404** |
| 2026-11-23 | 29 | 0.15 | 0.0011 |
| 2026-11-24 | 72 | 0.84 | 0.0062 |

Every other day: no row, because nothing ran.

**Shape 1, the runaway query: one day, one SKU.** 2026-11-22 is 62 % of the
total, on one SKU, Analysis. It is not one bad query but the same thing run
many times: the day we built and fixed the dbt project, every `dbt build`
re-ran the 51 tests, and each test on a view scanned the bronze files again.
It is also the only one of the five shapes a budget alert could catch, and at
this size it would not.

Asked in the lesson's order:

- **What is growing?** The bucket: 0.1436 GiB on 2026-11-05, 0.7725 GiB on
  2026-11-24, 5.4 times larger in 19 days. The connector lands a full copy of
  `customer` and `product` every day, and `extract_orders.py` and the
  clickstream consumer add their files. That is shape 2 starting: a slope, never
  a spike, slowed but not stopped by the lifecycle rule, and invisible to a
  budget alert.
  The object count makes it also a shape 3 (small-file overhead): in lesson 2,
  writing bronze once cost 5.8 times a month of storing it.
- **What is here that nobody can account for?** A dataset `g05_review_tmp_gold`
  appeared in the job history on 2026-11-24 (a review build) and was gone when
  checked the same day. What runs on a schedule (the connector every 24 h,
  `extract_orders.py` daily at 06:00) runs on the platform machine and only
  writes files, so the shape-4 risk is a forgotten job there, not in Google
  Cloud.

## 4 · One optimisation, with a before and an after

The dbt tests are the largest line, and four of the nodes in each build read
the view `int_orders_without_twins`: `fct_order_items` and the three tests on
it. A view stores nothing, so the deduplication of the twin orders (every
order line read and grouped) ran four times per build. ADR-0005 named this
exact case under "what would change our mind".

| | |
|---|---|
| **What we measured** | bytes billed by the four nodes that read `int_orders_without_twins` in one build (the model itself, its three tests, and `fct_order_items`), from `INFORMATION_SCHEMA.JOBS_BY_PROJECT`, without cache (dbt jobs do not hit the cache: 0 of 595) |
| **Before, on 2026-11-24 21:31 UTC** (a full `dbt build`, 864.0 MiB in 72 jobs) | **269.0 MiB per build**: `fct_order_items` 99.0 MiB (job `2e7f7ba9-7ef0-4d5e-9f03-577ced94979d`), `assert_history_orders_halved` 61.0 (`c951d3ff-5444-4cbb-87eb-4eb2fe594ad0`), `unique_…_order_id` 55.0 (`7c4c814e-c703-4685-9321-10b31a031baf`), `not_null_…_order_id` 54.0 (`094580b5-b47d-4427-a862-859ecc17cda8`); the view itself 0 |
| **The change** | `int_orders_without_twins` materialised as a table instead of a view (one line, `config(materialized='table')`, commit d45fac8); nothing else |
| **After, on 2026-11-24 21:59 UTC** | **138.0 MiB per build**: building the table 58.0 MiB (`d3a95a92-daed-4b89-bff7-0f1d9ae8cec1`), `assert_history_orders_halved` 20.0 (`edc3369d-ee46-4dd6-be0c-1a8f399c135a`), `unique_…_order_id` 10.0 (`e7b643b7-a7b3-4180-9e9b-f61fc3cd04b2`) and `not_null_…_order_id` 10.0 (`9b6f33e7-9fc8-4815-859b-fe9fdec3c1ae`), both at the 10 MiB minimum, and `fct_order_items` 40.0 (`0fc7f392-d747-4452-9103-59e1f5156337`) |
| **Difference** | **131.0 MiB less per build (−48.7 %)**; the whole build goes from 864.0 to about 733.0 MiB (−15.2 %) |
| **At $7.50/TiB** | $0.0019 → $0.0010 per build, $0.0009 saved; the whole build $0.0062 → $0.0052. Once a day, the ML team's need: **$0.028 a month saved** at list price, $0.00 billed inside the free tier. The table stores 7,150,080 bytes (115,318 rows) in `g05_silver`, inside the free 10 GiB |

**How the after was taken, and its limits.** The full `dbt build` of
2026-11-24 21:58 UTC stopped before these nodes: the test
`accepted_range` on `stg_order_items.quantity` failed on one order line
(order 225922, quantity −50), so dbt skipped everything downstream, as it
should. That line was not data from the shop: it came from
`bronze/airbyte/order_items/zz_l07_firedrill_poison.parquet`, a file written
on purpose at 21:38 UTC for a lesson 7 fire drill and deleted afterwards (it
is still in the bucket's soft delete). The test stopped the poison, which is
what the drill checks; we did not bypass it to write that line into gold. The model and
its three tests were built with `dbt build --select int_orders_without_twins`,
and `fct_order_items` was measured by running its compiled `SELECT` once,
without writing the table (a `CREATE TABLE AS SELECT` bills the bytes its
`SELECT` reads). A dry run was no use: it counts 0 bytes for the external
tables over bronze. The three tests passed, as before. The data had grown by a
few orders between the two dates, which works against the after, not for it.

**What would have told us we were wrong:** if the four nodes together billed
no less after the change than before. Building the table costs one scan of the
order lines (58.0 MiB, about what one test paid before); if the mart and the
three tests had not saved more than that, the table would only have moved the
cost around. They saved 189.0 MiB for 58.0 spent. A second signal would have
been a test result changing: the table must compute what the view computed.

**To check it on the next full build**, from `transform/`, then:

```sql
SELECT COUNT(*) AS jobs, SUM(total_bytes_billed) / POW(1024, 2) AS mib
FROM `region-europe-west1`.INFORMATION_SCHEMA.JOBS_BY_PROJECT
WHERE creation_time BETWEEN TIMESTAMP('<start>') AND TIMESTAMP('<end>')
  AND user_email = '<who ran it>'
  AND query LIKE '%"app": "dbt"%'
```

## 5 · The ledger

One row per resource we own. Measured on **2026-11-24**. Estimates are monthly,
at list price, before the free tiers.

| Resource | What it is | What drives its cost | Published unit price | Price read on | Estimate |
|---|---|---|---|---|---|
| `gs://data-engineering-i1-g05` | Bronze bucket: three ingestion roads and the clickstream land here | bytes stored (0.7725 GiB), Class A writes (one object per table per day), lifecycle moves | Standard $0.02/GiB-month; Class A $0.005 per 1,000 | 2026-11-05 | **$0.016 a month** stored, plus writes (L02: $0.017 for 3,312 objects) |
| `gs://data-engineering-i1-g05-tfstate` | Terraform state, versioned, made by hand (ADR-0008) | bytes stored (20,986 bytes, all versions) | Standard $0.02/GiB-month | 2026-11-05 | **< $0.001 a month** |
| `g05_bronze` | 22 external tables over the bucket's files | nothing stored; every read scans the files, billed as Analysis below | $7.50/TiB read | 2026-11-24 | counted in the queries row |
| `g05_warehouse` | 13 native tables of lesson 4, partitioned by day | bytes stored (389,509,152 bytes, 0.3628 GiB); long-term rate for partitions unchanged 90 days | Active logical $0.020/GiB-month, long-term $0.010; first 10 GiB free | 2026-11-24 | **$0.0073 a month** at list price; $0 billed |
| `g05_silver` | dbt staging and intermediate views; one table since L09 | views store nothing; `int_orders_without_twins` stores 7,150,080 bytes (0.0067 GiB), rewritten every build so always active | as above | 2026-11-24 | **$0.0001 a month** at list price; $0 billed |
| `g05_gold` | 4 dbt mart tables | bytes stored (42,623,083 bytes, 0.0397 GiB), rewritten every build so always active | as above | 2026-11-24 | **$0.0008 a month** at list price; $0 billed |
| BigQuery queries | dbt builds and tests, queries by hand | bytes scanned | $7.50/TiB, first TiB free each month | 2026-11-24 | **$0.065** for 2026-10-01 to 11-24 at list price; $0 billed |
| Images `louisec13012/g05-dbt`, `g05-ingestion` | Docker Hub, public (ADR-0006) | nothing on a free account | free: unlimited public repositories | 2026-11-22 | **$0** |
| Platform machine (Dhia's Mac) | Runs the Airbyte connector (every 24 h), `extract_orders.py` (daily, launchd) and `consume_clickstream.py` (L03) | electricity and the machine, outside Google Cloud | — | — | not on any bill; not measured |

Not in the ledger because it does not exist yet: the Airflow stack of lesson 7
is planned, not built; the images do not run on a schedule anywhere.
