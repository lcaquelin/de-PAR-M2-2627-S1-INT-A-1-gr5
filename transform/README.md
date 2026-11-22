# dbt project: silver and gold

Builds silver (`g05_silver`) and gold (`g05_gold`) in BigQuery from the bronze
tables over the connector's road (`g05_bronze.airbyte_*`, ADR-0003). Staging
and intermediate models are views, marts are tables (ADR-0005).

## Run it from a clean checkout

You need Python 3.12 or later, the Google Cloud CLI, and a Google account with
access to the class project `data-engineering-i1`.

1. Log in once. dbt uses this login; there is no key file and no secret in the
   repository:

   ```
   gcloud auth application-default login
   ```

2. From this folder (`transform`), install dbt at the pinned versions,
   then the dbt packages at the versions in `package-lock.yml`:

   ```
   pip install -r requirements.txt
   dbt deps
   ```

3. Build and test everything, then check how old each source is:

   ```
   dbt build
   dbt source freshness
   ```

dbt finds its connection settings in `profiles.yml`, in this folder, because
you run it from here.

## The bronze tables it reads

dbt reads external tables in `g05_bronze`, which the repository creates with
`warehouse/00_bronze_airbyte_external.sql`. They already exist in the class
project. If one is missing, run the script once, from the repository root:

```
bq query --use_legacy_sql=false < warehouse/00_bronze_airbyte_external.sql
```

## Where things are

| Folder | What | Lands in |
|---|---|---|
| `models/sources.yml` | The bronze tables dbt reads, with their freshness thresholds and why | |
| `models/staging/` | One view per bronze table: one row per key, typed, with the defect it fixes named in its header | `g05_silver` |
| `models/intermediate/` | The orders without their twins, and the two joins that could copy rows, made safe: one country per customer (from their default address), one rating per product (reviews aggregated first) | `g05_silver` |
| `tests/` | Tests that need their own SQL: the twin orders removed | |
| `models/marts/` | The star schema: `fct_order_items`, `fct_daily_demand`, `dim_product`, `dim_date` | `g05_gold` |

The tests are in the `.yml` file next to each model. The acceptance criteria
they check are listed in `docs/acceptance-criteria.md`, and the lineage graph
is in `docs/lineage.md`.

## Every defect of the data dictionary, and where it is handled

Each defect recorded in `docs/data-dictionary.md` is handled in exactly one
staging model, or left alone with a reason.

| Defect (data dictionary) | Where | What |
|---|---|---|
| `_csv_index` on 25 tables | No model | Left alone: it came with the L02 CSV export, and these models read the connector's road, which has no such column |
| `orders.discount_id` empty in every row | `stg_orders` | Left alone: kept and nullable, since the shop can still fill it; no mart uses it |
| `product.p_name` empty in 6 rows | `stg_products` | Fixed: trimmed, and a blank name becomes NULL, so a test can see it |
| `product.price` overwritten in the source | `stg_products` | Left alone: only the latest catalogue price exists; the price paid is `price_at_purchase` |
| `review.r_desc` empty in 14 rows | `stg_reviews` | Fixed: text and title trimmed, and a blank one becomes NULL |
| `customer_payment.is_default` always 1 | No model | Left alone: no model reads `customer_payment` |
| `shipment.status` overwritten, `shipment.actual_delivery_date` empty in 3,881 rows | No model | Left alone: no model reads `shipment` |
| `seller.seller_name` empty in every row | No model | Left alone: no model reads `seller` |

One defect is not in the data dictionary but in the dataset card of
albert-marketplace: every order of the history appears twice, with a twin dated
a few days later under another `order_id`. It is removed in
`int_orders_without_twins`, which needs the order lines as well as the orders,
and checked by `tests/assert_history_orders_halved.sql`.
