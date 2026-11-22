# Reproducing an image from nothing

What this page proves: the dbt runner image, deleted from the machine and
pulled back from Docker Hub by its tag, is the same image (same digest) and
runs the same job to the same result.

- **Image:** `louisec13012/g05-dbt:a77856d`, built from `transform/Dockerfile`
  at commit `a77856d` (tags and registry: ADR-0006).
- **Job:** `dbt build`, the whole dbt project: 14 models and 51 tests.
- **Machine:** Louise's PC, Windows with Docker Desktop (WSL 2), on
  2026-11-22. dbt prints its times in UTC; Paris is UTC+1.
- **Prompt:** the long folder path of the prompt is shortened to
  `PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5>`. Nothing else is changed in the
  transcripts.

## The input, pinned

dbt reads the Airbyte files in `gs://data-engineering-i1-g05/bronze/airbyte/`
through the external tables of `warehouse/00_bronze_airbyte_external.sql`.
Airbyte adds files there once every 24 hours, so a sync between the two runs
would change the result. The total size of those files was measured before
the first run and after the second: the same number of bytes, so no file was
added in between and both runs read the same input.

We reproduced the dbt image rather than the ingestion image on purpose: the
ingestion job with a fixed input is `land_export.py` on the legacy CSV export,
and that export holds passwords and card numbers in clear (ADR-0001), so it
stays on the platform machine rather than being copied to another laptop for a
test.

## The result

| | First run: the image as built | Second run: the image pulled back |
|---|---|---|
| Input, `bronze/airbyte` | 441,545,573 bytes | 441,545,573 bytes |
| `dbt build` | `Done. PASS=64 WARN=1 ERROR=0` | `Done. PASS=64 WARN=1 ERROR=0` |
| `g05_gold.dim_date` | 4,018 rows | 4,018 rows |
| `g05_gold.dim_product` | 42,858 rows | 42,858 rows |
| `g05_gold.fct_daily_demand` | 208,694 rows | 208,694 rows |
| `g05_gold.fct_order_items` | 209,610 rows | 209,610 rows |

The warning is the same in both runs, and known since lesson 5
(`docs/acceptance-criteria.md`): six products have no name in the source, and
`not_null_dim_product_product_name` is set to warn, not fail.

## The digests, side by side

| Push | Pull, after the image was deleted |
|---|---|
| `a77856d: digest: sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828` | `Digest: sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828` |

The same digest: the image pulled back is, byte for byte, the image pushed.

## The transcript

### 1. Build and push, from a clean working tree

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> git status
>> git log --oneline -1
On branch l06/images-that-reproduce
Your branch is up to date with 'origin/l06/images-that-reproduce'.

nothing to commit, working tree clean
a77856d (HEAD -> l06/images-that-reproduce, origin/l06/images-that-reproduce) l06: dbt runner Dockerfile (pinned base, non-root, packages from the lock file)
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker build -f transform/Dockerfile -t louisec13012/g05-dbt:a77856d .
[+] Building 1.2s (14/14) FINISHED                                                                  docker:desktop-linux
 => [internal] load build definition from Dockerfile                                                                0.0s
 => => transferring dockerfile: 1.78kB                                                                              0.0s
 => [internal] load metadata for docker.io/library/python:3.12.12-slim-bookworm                                     1.0s
 => [auth] library/python:pull token for registry-1.docker.io                                                       0.0s
 => [internal] load .dockerignore                                                                                   0.0s
 => => transferring context: 1.37kB                                                                                 0.0s
 => [1/8] FROM docker.io/library/python:3.12.12-slim-bookworm@sha256:593bd06efe90efa80dc4eee3948be7c0fde4134606dd4  0.0s
 => => resolve docker.io/library/python:3.12.12-slim-bookworm@sha256:593bd06efe90efa80dc4eee3948be7c0fde4134606dd4  0.0s
 => [internal] load build context                                                                                   0.0s
 => => transferring context: 2.26kB                                                                                 0.0s
 => CACHED [2/8] RUN useradd --create-home --uid 10001 app                                                          0.0s
 => CACHED [3/8] WORKDIR /app                                                                                       0.0s
 => CACHED [4/8] COPY transform/requirements.txt .                                                                  0.0s
 => CACHED [5/8] RUN pip install --no-cache-dir -r requirements.txt                                                 0.0s
 => CACHED [6/8] COPY --chown=app:app transform/ transform/                                                         0.0s
 => CACHED [7/8] WORKDIR /app/transform                                                                             0.0s
 => CACHED [8/8] RUN dbt deps                                                                                       0.0s
 => exporting to image                                                                                              0.1s
 => => exporting layers                                                                                             0.0s
 => => exporting manifest sha256:3848b1209c5a21d7cf781a402938b58910b9c2da2b7648a324fd25f580d3efe4                   0.0s
 => => exporting config sha256:02e1052c354a9ed4e62704c01f41df5fdeee753da6bbd40e36809628f7164caa                     0.0s
 => => exporting attestation manifest sha256:6f93b14c37911405b90aa6c68292bcf4e3cde469c76beecfe7e0a81db423fa01       0.0s
 => => exporting manifest list sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828              0.0s
 => => naming to docker.io/louisec13012/g05-dbt:a77856d                                                             0.0s
 => => unpacking to docker.io/louisec13012/g05-dbt:a77856d                                                          0.0s

View build details: docker-desktop://dashboard/build/desktop-linux/desktop-linux/7orjckcqsq8dryojnbdohwjq6
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker push louisec13012/g05-dbt:a77856d
The push refers to repository [docker.io/louisec13012/g05-dbt]
2e8ff2a71e95: Pushed
287ea349504e: Pushed
44136fa355b3: Mounted from clickhouse/clickhouse-server
84a2afebaf4d: Pushed
f9f25941dc13: Pushed
dbeb2af0e7bd: Pushed
53c31e8b9c29: Pushed
7dd8fbd236ad: Pushed
a46d93cc7879: Pushed
2ad90ee71b19: Pushed
9f26d91311bc: Pushed
4f4fb700ef54: Mounted from library/redis
8da4eb8ecb31: Pushed
a77856d: digest: sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828 size: 856
```

### 2. The input, before the first run

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> gcloud storage du --summarize gs://data-engineering-i1-g05/bronze/airbyte
441545573    gs://data-engineering-i1-g05/bronze/airbyte
```

### 3. First run, with the image as built

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm -v "$env:APPDATA\gcloud\application_default_credentials.json:/secrets/adc.json:ro" -e GOOGLE_APPLICATION_CREDENTIALS=/secrets/adc.json louisec13012/g05-dbt:a77856d build
18:57:06  Running with dbt=1.12.7
18:57:07  Registered adapter: bigquery=1.12.4
18:57:07  Unable to do partial parsing because saved manifest not found. Starting full parse.
18:57:09  Found 14 models, 1 analysis, 51 data tests, 7 sources, 679 macros
18:57:09
18:57:09  Concurrency: 4 threads (target='dev')
18:57:09
WARNING:google.auth._default:No project ID could be determined. Consider running `gcloud config set project` or setting the GOOGLE_CLOUD_PROJECT environment variable
18:57:10  1 of 65 START sql table model g05_gold.dim_date ................................ [RUN]
18:57:10  2 of 65 START sql view model g05_silver.stg_customer_shipping .................. [RUN]
18:57:10  3 of 65 START sql view model g05_silver.stg_order_items ........................ [RUN]
18:57:10  4 of 65 START sql view model g05_silver.stg_orders ............................. [RUN]
18:57:11  3 of 65 OK created sql view model g05_silver.stg_order_items ................... [CREATE VIEW (0 processed) in 0.98s]
18:57:11  2 of 65 OK created sql view model g05_silver.stg_customer_shipping ............. [CREATE VIEW (0 processed) in 0.99s]
18:57:11  5 of 65 START sql view model g05_silver.stg_product_reviews .................... [RUN]
18:57:11  6 of 65 START sql view model g05_silver.stg_products ........................... [RUN]
18:57:11  4 of 65 OK created sql view model g05_silver.stg_orders ........................ [CREATE VIEW (0 processed) in 1.02s]
18:57:11  7 of 65 START sql view model g05_silver.stg_reviews ............................ [RUN]
18:57:12  5 of 65 OK created sql view model g05_silver.stg_product_reviews ............... [CREATE VIEW (0 processed) in 0.63s]
18:57:12  8 of 65 START sql view model g05_silver.stg_shipping_details ................... [RUN]
18:57:12  7 of 65 OK created sql view model g05_silver.stg_reviews ....................... [CREATE VIEW (0 processed) in 0.61s]
18:57:12  9 of 65 START test dbt_utils_accepted_range_stg_order_items_quantity__1 ........ [RUN]
18:57:12  6 of 65 OK created sql view model g05_silver.stg_products ...................... [CREATE VIEW (0 processed) in 0.66s]
18:57:12  10 of 65 START test dbt_utils_unique_combination_of_columns_stg_order_items_order_id__product_id  [RUN]
18:57:12  1 of 65 OK created sql table model g05_gold.dim_date ........................... [CREATE TABLE (4.0k rows, 0 processed) in 1.89s]
18:57:12  11 of 65 START test not_null_stg_order_items_order_id .......................... [RUN]
18:57:12  8 of 65 OK created sql view model g05_silver.stg_shipping_details .............. [CREATE VIEW (0 processed) in 0.69s]
18:57:12  12 of 65 START test not_null_stg_order_items_product_id ........................ [RUN]
18:57:13  11 of 65 PASS not_null_stg_order_items_order_id ................................ [PASS in 1.22s]
18:57:13  13 of 65 START test dbt_utils_unique_combination_of_columns_stg_customer_shipping_address_id__customer_id  [RUN]
18:57:13  9 of 65 PASS dbt_utils_accepted_range_stg_order_items_quantity__1 .............. [PASS in 1.62s]
18:57:13  14 of 65 START test not_null_stg_customer_shipping_address_id .................. [RUN]
18:57:13  10 of 65 PASS dbt_utils_unique_combination_of_columns_stg_order_items_order_id__product_id  [PASS in 1.64s]
18:57:13  15 of 65 START test not_null_stg_customer_shipping_customer_id ................. [RUN]
18:57:14  12 of 65 PASS not_null_stg_order_items_product_id .............................. [PASS in 1.12s]
18:57:14  16 of 65 START test not_null_stg_orders_order_date ............................. [RUN]
18:57:14  15 of 65 PASS not_null_stg_customer_shipping_customer_id ....................... [PASS in 1.07s]
18:57:14  17 of 65 START test not_null_stg_orders_order_id ............................... [RUN]
18:57:14  14 of 65 PASS not_null_stg_customer_shipping_address_id ........................ [PASS in 1.13s]
18:57:14  18 of 65 START test unique_stg_orders_order_id ................................. [RUN]
18:57:15  13 of 65 PASS dbt_utils_unique_combination_of_columns_stg_customer_shipping_address_id__customer_id  [PASS in 1.38s]
18:57:15  19 of 65 START test dbt_utils_unique_combination_of_columns_stg_product_reviews_product_id__review_id  [RUN]
18:57:15  16 of 65 PASS not_null_stg_orders_order_date ................................... [PASS in 1.27s]
18:57:15  20 of 65 START test not_null_stg_product_reviews_product_id .................... [RUN]
18:57:16  17 of 65 PASS not_null_stg_orders_order_id ..................................... [PASS in 1.12s]
18:57:16  21 of 65 START test not_null_stg_product_reviews_review_id ..................... [RUN]
18:57:16  18 of 65 PASS unique_stg_orders_order_id ....................................... [PASS in 1.31s]
18:57:16  22 of 65 START test dbt_utils_accepted_range_stg_reviews_rating__5__1 .......... [RUN]
18:57:16  19 of 65 PASS dbt_utils_unique_combination_of_columns_stg_product_reviews_product_id__review_id  [PASS in 1.26s]
18:57:16  23 of 65 START test not_null_stg_reviews_review_id ............................. [RUN]
18:57:16  20 of 65 PASS not_null_stg_product_reviews_product_id .......................... [PASS in 1.05s]
18:57:16  24 of 65 START test unique_stg_reviews_review_id ............................... [RUN]
18:57:17  21 of 65 PASS not_null_stg_product_reviews_review_id ........................... [PASS in 1.09s]
18:57:17  25 of 65 START test not_null_stg_products_product_id ........................... [RUN]
18:57:17  23 of 65 PASS not_null_stg_reviews_review_id ................................... [PASS in 0.97s]
18:57:17  26 of 65 START test unique_stg_products_product_id ............................. [RUN]
18:57:17  22 of 65 PASS dbt_utils_accepted_range_stg_reviews_rating__5__1 ................ [PASS in 1.10s]
18:57:17  27 of 65 START test not_null_dim_date_date_day ................................. [RUN]
18:57:17  24 of 65 PASS unique_stg_reviews_review_id ..................................... [PASS in 1.15s]
18:57:17  28 of 65 START test unique_dim_date_date_day ................................... [RUN]
18:57:18  27 of 65 PASS not_null_dim_date_date_day ....................................... [PASS in 0.65s]
18:57:18  29 of 65 START test not_null_stg_shipping_details_address_id ................... [RUN]
18:57:18  28 of 65 PASS unique_dim_date_date_day ......................................... [PASS in 0.64s]
18:57:18  30 of 65 START test not_null_stg_shipping_details_country ...................... [RUN]
18:57:18  25 of 65 PASS not_null_stg_products_product_id ................................. [PASS in 1.08s]
18:57:18  31 of 65 START test unique_stg_shipping_details_address_id ..................... [RUN]
18:57:18  26 of 65 PASS unique_stg_products_product_id ................................... [PASS in 1.13s]
18:57:18  32 of 65 START sql view model g05_silver.int_orders_without_twins .............. [RUN]
18:57:19  29 of 65 PASS not_null_stg_shipping_details_address_id ......................... [PASS in 1.09s]
18:57:19  33 of 65 START sql view model g05_silver.int_product_ratings ................... [RUN]
18:57:19  32 of 65 OK created sql view model g05_silver.int_orders_without_twins ......... [CREATE VIEW (0 processed) in 0.81s]
18:57:19  34 of 65 START test assert_history_orders_halved ............................... [RUN]
18:57:19  30 of 65 PASS not_null_stg_shipping_details_country ............................ [PASS in 1.22s]
18:57:19  35 of 65 START test not_null_int_orders_without_twins_order_id ................. [RUN]
18:57:19  31 of 65 PASS unique_stg_shipping_details_address_id ........................... [PASS in 1.17s]
18:57:19  36 of 65 START test unique_int_orders_without_twins_order_id ................... [RUN]
18:57:19  33 of 65 OK created sql view model g05_silver.int_product_ratings .............. [CREATE VIEW (0 processed) in 0.84s]
18:57:19  37 of 65 START sql view model g05_silver.int_customer_country .................. [RUN]
18:57:21  34 of 65 PASS assert_history_orders_halved ..................................... [PASS in 1.82s]
18:57:21  38 of 65 START test dbt_utils_accepted_range_int_product_ratings_average_rating__5__1  [RUN]
18:57:21  37 of 65 OK created sql view model g05_silver.int_customer_country ............. [CREATE VIEW (0 processed) in 1.17s]
18:57:21  39 of 65 START test not_null_int_product_ratings_product_id .................... [RUN]
18:57:21  35 of 65 PASS not_null_int_orders_without_twins_order_id ....................... [PASS in 1.91s]
18:57:21  40 of 65 START test unique_int_product_ratings_product_id ...................... [RUN]
18:57:21  36 of 65 PASS unique_int_orders_without_twins_order_id ......................... [PASS in 2.28s]
18:57:21  41 of 65 START test not_null_int_customer_country_country ...................... [RUN]
18:57:22  38 of 65 PASS dbt_utils_accepted_range_int_product_ratings_average_rating__5__1  [PASS in 1.62s]
18:57:22  42 of 65 START test not_null_int_customer_country_customer_id .................. [RUN]
18:57:22  39 of 65 PASS not_null_int_product_ratings_product_id .......................... [PASS in 1.60s]
18:57:22  43 of 65 START test unique_int_customer_country_customer_id .................... [RUN]
18:57:22  40 of 65 PASS unique_int_product_ratings_product_id ............................ [PASS in 1.70s]
18:57:22  44 of 65 START sql table model g05_gold.dim_product ............................ [RUN]
18:57:23  41 of 65 PASS not_null_int_customer_country_country ............................ [PASS in 1.53s]
18:57:24  42 of 65 PASS not_null_int_customer_country_customer_id ........................ [PASS in 1.43s]
18:57:24  43 of 65 PASS unique_int_customer_country_customer_id .......................... [PASS in 1.57s]
18:57:24  45 of 65 START sql table model g05_gold.fct_order_items ........................ [RUN]
18:57:25  44 of 65 OK created sql table model g05_gold.dim_product ....................... [CREATE TABLE (42.9k rows, 32.9 MiB processed) in 2.55s]
18:57:25  46 of 65 START test dbt_utils_accepted_range_dim_product_average_rating__5__1 .. [RUN]
18:57:25  47 of 65 START test not_null_dim_product_product_id ............................ [RUN]
18:57:25  48 of 65 START test not_null_dim_product_product_name .......................... [RUN]
18:57:26  48 of 65 WARN 6 not_null_dim_product_product_name .............................. [WARN 6 in 0.77s]
18:57:26  49 of 65 START test not_null_dim_product_review_count .......................... [RUN]
18:57:26  47 of 65 PASS not_null_dim_product_product_id .................................. [PASS in 0.82s]
18:57:26  50 of 65 START test unique_dim_product_product_id .............................. [RUN]
18:57:26  46 of 65 PASS dbt_utils_accepted_range_dim_product_average_rating__5__1 ........ [PASS in 0.96s]
18:57:27  49 of 65 PASS not_null_dim_product_review_count ................................ [PASS in 0.91s]
18:57:27  50 of 65 PASS unique_dim_product_product_id .................................... [PASS in 0.98s]
18:57:28  45 of 65 OK created sql table model g05_gold.fct_order_items ................... [CREATE TABLE (209.6k rows, 98.5 MiB processed) in 4.59s]
18:57:28  51 of 65 START test dbt_utils_accepted_range_fct_order_items_quantity__1 ....... [RUN]
18:57:28  52 of 65 START test dbt_utils_unique_combination_of_columns_fct_order_items_order_id__product_id  [RUN]
18:57:28  53 of 65 START test not_null_fct_order_items_country ........................... [RUN]
18:57:28  54 of 65 START test not_null_fct_order_items_order_date ........................ [RUN]
18:57:29  53 of 65 PASS not_null_fct_order_items_country ................................. [PASS in 0.92s]
18:57:29  55 of 65 START test not_null_fct_order_items_order_id .......................... [RUN]
18:57:29  54 of 65 PASS not_null_fct_order_items_order_date .............................. [PASS in 0.93s]
18:57:29  56 of 65 START test not_null_fct_order_items_product_id ........................ [RUN]
18:57:29  51 of 65 PASS dbt_utils_accepted_range_fct_order_items_quantity__1 ............. [PASS in 0.95s]
18:57:29  57 of 65 START test relationships_fct_order_items_order_date__date_day__ref_dim_date_  [RUN]
18:57:29  52 of 65 PASS dbt_utils_unique_combination_of_columns_fct_order_items_order_id__product_id  [PASS in 0.96s]
18:57:29  58 of 65 START test relationships_fct_order_items_product_id__product_id__ref_dim_product_  [RUN]
18:57:30  55 of 65 PASS not_null_fct_order_items_order_id ................................ [PASS in 0.68s]
18:57:30  56 of 65 PASS not_null_fct_order_items_product_id .............................. [PASS in 0.68s]
18:57:30  59 of 65 START sql table model g05_gold.fct_daily_demand ....................... [RUN]
18:57:30  57 of 65 PASS relationships_fct_order_items_order_date__date_day__ref_dim_date_  [PASS in 0.68s]
18:57:30  58 of 65 PASS relationships_fct_order_items_product_id__product_id__ref_dim_product_  [PASS in 0.72s]
18:57:33  59 of 65 OK created sql table model g05_gold.fct_daily_demand .................. [CREATE TABLE (208.7k rows, 12.0 MiB processed) in 2.65s]
18:57:33  60 of 65 START test dbt_utils_unique_combination_of_columns_fct_daily_demand_product_id__country__order_date  [RUN]
18:57:33  61 of 65 START test not_null_fct_daily_demand_country .......................... [RUN]
18:57:33  62 of 65 START test not_null_fct_daily_demand_order_date ....................... [RUN]
18:57:33  63 of 65 START test not_null_fct_daily_demand_product_id ....................... [RUN]
18:57:33  60 of 65 PASS dbt_utils_unique_combination_of_columns_fct_daily_demand_product_id__country__order_date  [PASS in 0.71s]
18:57:33  64 of 65 START test relationships_fct_daily_demand_order_date__date_day__ref_dim_date_  [RUN]
18:57:33  63 of 65 PASS not_null_fct_daily_demand_product_id ............................. [PASS in 0.72s]
18:57:33  65 of 65 START test relationships_fct_daily_demand_product_id__product_id__ref_dim_product_  [RUN]
18:57:34  62 of 65 PASS not_null_fct_daily_demand_order_date ............................. [PASS in 0.81s]
18:57:34  61 of 65 PASS not_null_fct_daily_demand_country ................................ [PASS in 0.83s]
18:57:34  65 of 65 PASS relationships_fct_daily_demand_product_id__product_id__ref_dim_product_  [PASS in 0.62s]
18:57:34  64 of 65 PASS relationships_fct_daily_demand_order_date__date_day__ref_dim_date_  [PASS in 0.71s]
18:57:34
18:57:34  Finished running 4 table models, 51 data tests, 10 view models in 0 hours 0 minutes and 25.24 seconds (25.24s).
18:57:34
18:57:34  Completed with 1 warning:
18:57:34
18:57:34  [WARNING]: in test not_null_dim_product_product_name (models/marts/schema.yml)
18:57:34  [WARNING]: Got 6 results, configured to warn if != 0
18:57:34
18:57:34    compiled code at target/compiled/marketplace/models/marts/schema.yml/not_null_dim_product_product_name.sql
18:57:34
18:57:34  Done. PASS=64 WARN=1 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=65
```

What it produced, counted in BigQuery:

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> bq --project_id=data-engineering-i1 query --use_legacy_sql=false "select 'dim_date' as model, count(*) as row_count from g05_gold.dim_date union all select 'dim_product', count(*) from g05_gold.dim_product union all select 'fct_daily_demand', count(*) from g05_gold.fct_daily_demand union all select 'fct_order_items', count(*) from g05_gold.fct_order_items order by model"
+------------------+-----------+
|      model       | row_count |
+------------------+-----------+
| dim_date         |      4018 |
| dim_product      |     42858 |
| fct_daily_demand |    208694 |
| fct_order_items  |    209610 |
+------------------+-----------+
```

### 4. The image deleted, then pulled back by its tag

`docker images` shows only its header line: the image is gone from the
machine. The pull then fetches it from Docker Hub. "Already exists" marks
layers this machine already held for other images (the Python base, for
instance); the digest at the end covers the whole image.

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker rmi louisec13012/g05-dbt:a77856d
>> docker images louisec13012/g05-dbt
Untagged: louisec13012/g05-dbt:a77856d
Deleted: sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828
                                                                                                     i Info →   U  In Use
IMAGE   ID             DISK USAGE   CONTENT SIZE   EXTRA
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker pull louisec13012/g05-dbt:a77856d
a77856d: Pulling from louisec13012/g05-dbt
8da4eb8ecb31: Pulling fs layer
8da4eb8ecb31: Already exists
4f4fb700ef54: Pull complete
2e8ff2a71e95: Already exists
a46d93cc7879: Pull complete
53c31e8b9c29: Pull complete
f9f25941dc13: Already exists
dbeb2af0e7bd: Already exists
2ad90ee71b19: Pull complete
7dd8fbd236ad: Pull complete
9f26d91311bc: Pull complete
44136fa355b3: Already exists
287ea349504e: Download complete
Digest: sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828
Status: Downloaded newer image for louisec13012/g05-dbt:a77856d
docker.io/louisec13012/g05-dbt:a77856d
```

### 5. Second run, with the image pulled back

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm -v "$env:APPDATA\gcloud\application_default_credentials.json:/secrets/adc.json:ro" -e GOOGLE_APPLICATION_CREDENTIALS=/secrets/adc.json louisec13012/g05-dbt:a77856d build
19:10:12  Running with dbt=1.12.7
19:10:14  Registered adapter: bigquery=1.12.4
19:10:14  Unable to do partial parsing because saved manifest not found. Starting full parse.
19:10:16  Found 14 models, 1 analysis, 51 data tests, 7 sources, 679 macros
19:10:16
19:10:16  Concurrency: 4 threads (target='dev')
19:10:16
WARNING:google.auth._default:No project ID could be determined. Consider running `gcloud config set project` or setting the GOOGLE_CLOUD_PROJECT environment variable
19:10:17  1 of 65 START sql table model g05_gold.dim_date ................................ [RUN]
19:10:17  2 of 65 START sql view model g05_silver.stg_customer_shipping .................. [RUN]
19:10:17  3 of 65 START sql view model g05_silver.stg_order_items ........................ [RUN]
19:10:17  4 of 65 START sql view model g05_silver.stg_orders ............................. [RUN]
19:10:18  3 of 65 OK created sql view model g05_silver.stg_order_items ................... [CREATE VIEW (0 processed) in 0.78s]
19:10:18  5 of 65 START sql view model g05_silver.stg_product_reviews .................... [RUN]
19:10:18  4 of 65 OK created sql view model g05_silver.stg_orders ........................ [CREATE VIEW (0 processed) in 0.77s]
19:10:18  6 of 65 START sql view model g05_silver.stg_products ........................... [RUN]
19:10:18  2 of 65 OK created sql view model g05_silver.stg_customer_shipping ............. [CREATE VIEW (0 processed) in 0.93s]
19:10:18  7 of 65 START sql view model g05_silver.stg_reviews ............................ [RUN]
19:10:18  6 of 65 OK created sql view model g05_silver.stg_products ...................... [CREATE VIEW (0 processed) in 0.55s]
19:10:18  8 of 65 START sql view model g05_silver.stg_shipping_details ................... [RUN]
19:10:18  5 of 65 OK created sql view model g05_silver.stg_product_reviews ............... [CREATE VIEW (0 processed) in 0.59s]
19:10:18  9 of 65 START test dbt_utils_accepted_range_stg_order_items_quantity__1 ........ [RUN]
19:10:18  7 of 65 OK created sql view model g05_silver.stg_reviews ....................... [CREATE VIEW (0 processed) in 0.63s]
19:10:18  10 of 65 START test dbt_utils_unique_combination_of_columns_stg_order_items_order_id__product_id  [RUN]
19:10:19  1 of 65 OK created sql table model g05_gold.dim_date ........................... [CREATE TABLE (4.0k rows, 0 processed) in 1.81s]
19:10:19  11 of 65 START test not_null_stg_order_items_order_id .......................... [RUN]
19:10:19  8 of 65 OK created sql view model g05_silver.stg_shipping_details .............. [CREATE VIEW (0 processed) in 0.55s]
19:10:19  12 of 65 START test not_null_stg_order_items_product_id ........................ [RUN]
19:10:20  10 of 65 PASS dbt_utils_unique_combination_of_columns_stg_order_items_order_id__product_id  [PASS in 1.27s]
19:10:20  13 of 65 START test not_null_stg_orders_order_date ............................. [RUN]
19:10:20  9 of 65 PASS dbt_utils_accepted_range_stg_order_items_quantity__1 .............. [PASS in 1.49s]
19:10:20  14 of 65 START test not_null_stg_orders_order_id ............................... [RUN]
19:10:20  11 of 65 PASS not_null_stg_order_items_order_id ................................ [PASS in 1.11s]
19:10:20  15 of 65 START test unique_stg_orders_order_id ................................. [RUN]
19:10:20  12 of 65 PASS not_null_stg_order_items_product_id .............................. [PASS in 1.17s]
19:10:20  16 of 65 START test dbt_utils_unique_combination_of_columns_stg_customer_shipping_address_id__customer_id  [RUN]
19:10:21  14 of 65 PASS not_null_stg_orders_order_id ..................................... [PASS in 1.05s]
19:10:21  17 of 65 START test not_null_stg_customer_shipping_address_id .................. [RUN]
19:10:21  13 of 65 PASS not_null_stg_orders_order_date ................................... [PASS in 1.08s]
19:10:21  18 of 65 START test not_null_stg_customer_shipping_customer_id ................. [RUN]
19:10:21  15 of 65 PASS unique_stg_orders_order_id ....................................... [PASS in 1.11s]
19:10:21  19 of 65 START test not_null_stg_products_product_id ........................... [RUN]
19:10:21  16 of 65 PASS dbt_utils_unique_combination_of_columns_stg_customer_shipping_address_id__customer_id  [PASS in 1.30s]
19:10:21  20 of 65 START test unique_stg_products_product_id ............................. [RUN]
19:10:22  17 of 65 PASS not_null_stg_customer_shipping_address_id ........................ [PASS in 1.05s]
19:10:22  21 of 65 START test dbt_utils_unique_combination_of_columns_stg_product_reviews_product_id__review_id  [RUN]
19:10:22  18 of 65 PASS not_null_stg_customer_shipping_customer_id ....................... [PASS in 1.10s]
19:10:22  22 of 65 START test not_null_stg_product_reviews_product_id .................... [RUN]
19:10:22  19 of 65 PASS not_null_stg_products_product_id ................................. [PASS in 1.05s]
19:10:22  23 of 65 START test not_null_stg_product_reviews_review_id ..................... [RUN]
19:10:22  20 of 65 PASS unique_stg_products_product_id ................................... [PASS in 1.17s]
19:10:22  24 of 65 START test dbt_utils_accepted_range_stg_reviews_rating__5__1 .......... [RUN]
19:10:23  23 of 65 PASS not_null_stg_product_reviews_review_id ........................... [PASS in 0.97s]
19:10:23  25 of 65 START test not_null_stg_reviews_review_id ............................. [RUN]
19:10:23  21 of 65 PASS dbt_utils_unique_combination_of_columns_stg_product_reviews_product_id__review_id  [PASS in 1.15s]
19:10:23  26 of 65 START test unique_stg_reviews_review_id ............................... [RUN]
19:10:23  22 of 65 PASS not_null_stg_product_reviews_product_id .......................... [PASS in 1.20s]
19:10:23  27 of 65 START test not_null_dim_date_date_day ................................. [RUN]
19:10:23  24 of 65 PASS dbt_utils_accepted_range_stg_reviews_rating__5__1 ................ [PASS in 1.02s]
19:10:23  28 of 65 START test unique_dim_date_date_day ................................... [RUN]
19:10:24  27 of 65 PASS not_null_dim_date_date_day ....................................... [PASS in 0.69s]
19:10:24  29 of 65 START test not_null_stg_shipping_details_address_id ................... [RUN]
19:10:24  25 of 65 PASS not_null_stg_reviews_review_id ................................... [PASS in 1.06s]
19:10:24  30 of 65 START test not_null_stg_shipping_details_country ...................... [RUN]
19:10:24  28 of 65 PASS unique_dim_date_date_day ......................................... [PASS in 0.57s]
19:10:24  31 of 65 START test unique_stg_shipping_details_address_id ..................... [RUN]
19:10:24  26 of 65 PASS unique_stg_reviews_review_id ..................................... [PASS in 1.28s]
19:10:24  32 of 65 START sql view model g05_silver.int_orders_without_twins .............. [RUN]
19:10:25  29 of 65 PASS not_null_stg_shipping_details_address_id ......................... [PASS in 1.03s]
19:10:25  33 of 65 START sql view model g05_silver.int_product_ratings ................... [RUN]
19:10:25  32 of 65 OK created sql view model g05_silver.int_orders_without_twins ......... [CREATE VIEW (0 processed) in 0.79s]
19:10:25  34 of 65 START test assert_history_orders_halved ............................... [RUN]
19:10:25  30 of 65 PASS not_null_stg_shipping_details_country ............................ [PASS in 1.13s]
19:10:25  35 of 65 START test not_null_int_orders_without_twins_order_id ................. [RUN]
19:10:25  31 of 65 PASS unique_stg_shipping_details_address_id ........................... [PASS in 1.29s]
19:10:25  36 of 65 START test unique_int_orders_without_twins_order_id ................... [RUN]
19:10:26  33 of 65 OK created sql view model g05_silver.int_product_ratings .............. [CREATE VIEW (0 processed) in 0.83s]
19:10:26  37 of 65 START sql view model g05_silver.int_customer_country .................. [RUN]
19:10:26  37 of 65 OK created sql view model g05_silver.int_customer_country ............. [CREATE VIEW (0 processed) in 0.81s]
19:10:26  38 of 65 START test dbt_utils_accepted_range_int_product_ratings_average_rating__5__1  [RUN]
19:10:27  34 of 65 PASS assert_history_orders_halved ..................................... [PASS in 1.76s]
19:10:27  39 of 65 START test not_null_int_product_ratings_product_id .................... [RUN]
19:10:27  35 of 65 PASS not_null_int_orders_without_twins_order_id ....................... [PASS in 1.73s]
19:10:27  40 of 65 START test unique_int_product_ratings_product_id ...................... [RUN]
19:10:27  36 of 65 PASS unique_int_orders_without_twins_order_id ......................... [PASS in 1.80s]
19:10:27  41 of 65 START test not_null_int_customer_country_country ...................... [RUN]
19:10:28  38 of 65 PASS dbt_utils_accepted_range_int_product_ratings_average_rating__5__1  [PASS in 1.22s]
19:10:28  42 of 65 START test not_null_int_customer_country_customer_id .................. [RUN]
19:10:28  39 of 65 PASS not_null_int_product_ratings_product_id .......................... [PASS in 1.16s]
19:10:28  43 of 65 START test unique_int_customer_country_customer_id .................... [RUN]
19:10:28  40 of 65 PASS unique_int_product_ratings_product_id ............................ [PASS in 1.25s]
19:10:28  44 of 65 START sql table model g05_gold.dim_product ............................ [RUN]
19:10:28  41 of 65 PASS not_null_int_customer_country_country ............................ [PASS in 1.36s]
19:10:29  42 of 65 PASS not_null_int_customer_country_customer_id ........................ [PASS in 1.30s]
19:10:29  43 of 65 PASS unique_int_customer_country_customer_id .......................... [PASS in 1.41s]
19:10:29  45 of 65 START sql table model g05_gold.fct_order_items ........................ [RUN]
19:10:30  44 of 65 OK created sql table model g05_gold.dim_product ....................... [CREATE TABLE (42.9k rows, 32.9 MiB processed) in 2.31s]
19:10:30  46 of 65 START test dbt_utils_accepted_range_dim_product_average_rating__5__1 .. [RUN]
19:10:30  47 of 65 START test not_null_dim_product_product_id ............................ [RUN]
19:10:30  48 of 65 START test not_null_dim_product_product_name .......................... [RUN]
19:10:31  48 of 65 WARN 6 not_null_dim_product_product_name .............................. [WARN 6 in 0.64s]
19:10:31  49 of 65 START test not_null_dim_product_review_count .......................... [RUN]
19:10:31  47 of 65 PASS not_null_dim_product_product_id .................................. [PASS in 0.72s]
19:10:31  50 of 65 START test unique_dim_product_product_id .............................. [RUN]
19:10:31  46 of 65 PASS dbt_utils_accepted_range_dim_product_average_rating__5__1 ........ [PASS in 0.82s]
19:10:32  49 of 65 PASS not_null_dim_product_review_count ................................ [PASS in 0.64s]
19:10:32  50 of 65 PASS unique_dim_product_product_id .................................... [PASS in 0.57s]
19:10:33  45 of 65 OK created sql table model g05_gold.fct_order_items ................... [CREATE TABLE (209.6k rows, 98.5 MiB processed) in 3.82s]
19:10:33  51 of 65 START test dbt_utils_accepted_range_fct_order_items_quantity__1 ....... [RUN]
19:10:33  52 of 65 START test dbt_utils_unique_combination_of_columns_fct_order_items_order_id__product_id  [RUN]
19:10:33  53 of 65 START test not_null_fct_order_items_country ........................... [RUN]
19:10:33  54 of 65 START test not_null_fct_order_items_order_date ........................ [RUN]
19:10:34  54 of 65 PASS not_null_fct_order_items_order_date .............................. [PASS in 0.63s]
19:10:34  55 of 65 START test not_null_fct_order_items_order_id .......................... [RUN]
19:10:34  53 of 65 PASS not_null_fct_order_items_country ................................. [PASS in 0.66s]
19:10:34  56 of 65 START test not_null_fct_order_items_product_id ........................ [RUN]
19:10:34  51 of 65 PASS dbt_utils_accepted_range_fct_order_items_quantity__1 ............. [PASS in 0.71s]
19:10:34  57 of 65 START test relationships_fct_order_items_order_date__date_day__ref_dim_date_  [RUN]
19:10:34  52 of 65 PASS dbt_utils_unique_combination_of_columns_fct_order_items_order_id__product_id  [PASS in 0.77s]
19:10:34  58 of 65 START test relationships_fct_order_items_product_id__product_id__ref_dim_product_  [RUN]
19:10:34  57 of 65 PASS relationships_fct_order_items_order_date__date_day__ref_dim_date_  [PASS in 0.61s]
19:10:34  58 of 65 PASS relationships_fct_order_items_product_id__product_id__ref_dim_product_  [PASS in 0.57s]
19:10:34  55 of 65 PASS not_null_fct_order_items_order_id ................................ [PASS in 0.71s]
19:10:35  56 of 65 PASS not_null_fct_order_items_product_id .............................. [PASS in 0.75s]
19:10:35  59 of 65 START sql table model g05_gold.fct_daily_demand ....................... [RUN]
19:10:38  59 of 65 OK created sql table model g05_gold.fct_daily_demand .................. [CREATE TABLE (208.7k rows, 12.0 MiB processed) in 3.28s]
19:10:38  60 of 65 START test dbt_utils_unique_combination_of_columns_fct_daily_demand_product_id__country__order_date  [RUN]
19:10:38  61 of 65 START test not_null_fct_daily_demand_country .......................... [RUN]
19:10:38  62 of 65 START test not_null_fct_daily_demand_order_date ....................... [RUN]
19:10:38  63 of 65 START test not_null_fct_daily_demand_product_id ....................... [RUN]
19:10:38  61 of 65 PASS not_null_fct_daily_demand_country ................................ [PASS in 0.64s]
19:10:38  64 of 65 START test relationships_fct_daily_demand_order_date__date_day__ref_dim_date_  [RUN]
19:10:38  62 of 65 PASS not_null_fct_daily_demand_order_date ............................. [PASS in 0.65s]
19:10:38  65 of 65 START test relationships_fct_daily_demand_product_id__product_id__ref_dim_product_  [RUN]
19:10:39  60 of 65 PASS dbt_utils_unique_combination_of_columns_fct_daily_demand_product_id__country__order_date  [PASS in 0.72s]
19:10:39  63 of 65 PASS not_null_fct_daily_demand_product_id ............................. [PASS in 0.71s]
19:10:39  64 of 65 PASS relationships_fct_daily_demand_order_date__date_day__ref_dim_date_  [PASS in 0.65s]
19:10:39  65 of 65 PASS relationships_fct_daily_demand_product_id__product_id__ref_dim_product_  [PASS in 0.71s]
19:10:39
19:10:39  Finished running 4 table models, 51 data tests, 10 view models in 0 hours 0 minutes and 23.31 seconds (23.31s).
19:10:39
19:10:39  Completed with 1 warning:
19:10:39
19:10:39  [WARNING]: in test not_null_dim_product_product_name (models/marts/schema.yml)
19:10:39  [WARNING]: Got 6 results, configured to warn if != 0
19:10:39
19:10:39    compiled code at target/compiled/marketplace/models/marts/schema.yml/not_null_dim_product_product_name.sql
19:10:39
19:10:39  Done. PASS=64 WARN=1 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=65
```

What it produced, counted in BigQuery:

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> bq --project_id=data-engineering-i1 query --use_legacy_sql=false "select 'dim_date' as model, count(*) as row_count from g05_gold.dim_date union all select 'dim_product', count(*) from g05_gold.dim_product union all select 'fct_daily_demand', count(*) from g05_gold.fct_daily_demand union all select 'fct_order_items', count(*) from g05_gold.fct_order_items order by model"
+------------------+-----------+
|      model       | row_count |
+------------------+-----------+
| dim_date         |      4018 |
| dim_product      |     42858 |
| fct_daily_demand |    208694 |
| fct_order_items  |    209610 |
+------------------+-----------+
```

### 6. The input, after the second run

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> gcloud storage du --summarize gs://data-engineering-i1-g05/bronze/airbyte
441545573    gs://data-engineering-i1-g05/bronze/airbyte
```

## Pushes

Every pushed image, with the digest to roll back to (ADR-0006).

| Image | Tag (commit) | Pushed | Digest |
|---|---|---|---|
| `louisec13012/g05-dbt` | `a77856d` | 2026-11-22 | `sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828` |
| `louisec13012/g05-ingestion` | `3f5507b` | 2026-11-22 | `sha256:07923a3efa135fbc4cc4fef570a34d703bbd77aca6728b2f503aab3cd505169e` |

## The ingestion image: build, checks and push

`louisec13012/g05-ingestion:3f5507b`, built from `ingestion/Dockerfile` at
commit `3f5507b`: Python 3.14 and the library versions of the platform machine
(`ingestion/requirements.txt`). The checks show, in order: the Python version,
the user the jobs run as (not root), the library versions, and everything the
image holds in `/app` (no `.env`, no key). The push digest is the one the build
printed (`exporting manifest list`).

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> git status
>> git log --oneline -1
On branch l06/images-that-reproduce
Your branch is up to date with 'origin/l06/images-that-reproduce'.

nothing to commit, working tree clean
3f5507b (HEAD -> l06/images-that-reproduce, origin/l06/images-that-reproduce) l06: ingestion image on Python 3.14, as on the platform machine
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker build -f ingestion/Dockerfile -t louisec13012/g05-ingestion:3f5507b .
[+] Building 39.8s (12/12) FINISHED                                                                 docker:desktop-linux
 => [internal] load build definition from Dockerfile                                                                0.0s
 => => transferring dockerfile: 1.65kB                                                                              0.0s
 => [internal] load metadata for docker.io/library/python:3.14.6-slim-bookworm                                      2.2s
 => [auth] library/python:pull token for registry-1.docker.io                                                       0.0s
 => [internal] load .dockerignore                                                                                   0.0s
 => => transferring context: 1.37kB                                                                                 0.0s
 => [1/6] FROM docker.io/library/python:3.14.6-slim-bookworm@sha256:4c92ffcde4dd6f1ff72a24518f49fd4990b27134987dfa  4.9s
 => => resolve docker.io/library/python:3.14.6-slim-bookworm@sha256:4c92ffcde4dd6f1ff72a24518f49fd4990b27134987dfa  0.0s
 => => sha256:8603c0a5e324581b88410063cf0e3e994a8a7d735ced38d163085946abff1009 249B / 249B                          0.1s
 => => sha256:29699cdf379493bd68b047103bd598c0a2ad841bc5e655437439cde26b7cf03e 13.01MB / 13.01MB                    2.4s
 => => sha256:77bb653eeeca15452da33002ff5b45b4e8951f58f5a5b9bcb14da92bfe4e7cd4 3.52MB / 3.52MB                      0.5s
 => => sha256:039e6f9f9752f74a3ff4a6a224f64c7c864da16ed98f882107704328f41b9c42 28.23MB / 28.23MB                    3.9s
 => => extracting sha256:039e6f9f9752f74a3ff4a6a224f64c7c864da16ed98f882107704328f41b9c42                           0.5s
 => => extracting sha256:77bb653eeeca15452da33002ff5b45b4e8951f58f5a5b9bcb14da92bfe4e7cd4                           0.1s
 => => extracting sha256:29699cdf379493bd68b047103bd598c0a2ad841bc5e655437439cde26b7cf03e                           0.3s
 => => extracting sha256:8603c0a5e324581b88410063cf0e3e994a8a7d735ced38d163085946abff1009                           0.0s
 => [internal] load build context                                                                                   0.1s
 => => transferring context: 23.63kB                                                                                0.1s
 => [2/6] WORKDIR /app                                                                                              0.1s
 => [3/6] COPY ingestion/requirements.txt .                                                                         0.0s
 => [4/6] RUN pip install --no-cache-dir -r requirements.txt                                                       19.5s
 => [5/6] COPY ingestion/*.py ingestion/clickstream.schema.json ./                                                  0.1s
 => [6/6] RUN useradd --create-home --uid 10001 app                                                                 0.2s
 => exporting to image                                                                                             12.7s
 => => exporting layers                                                                                             9.4s
 => => exporting manifest sha256:5fb1b0419bc7b7d5cb44ed93229419b0fc9522ddb108aefa1e07f36af1cf0de8                   0.0s
 => => exporting config sha256:a4462f35f3fe49a5725a48d6f4e46c141e318eece5290d85d2c6e5fc4027cfb0                     0.0s
 => => exporting attestation manifest sha256:86b971c995aaf13223ff6b0e85effadc19be7c2fa14d1546ce19057c9fcd6cb5       0.0s
 => => exporting manifest list sha256:07923a3efa135fbc4cc4fef570a34d703bbd77aca6728b2f503aab3cd505169e              0.0s
 => => naming to docker.io/louisec13012/g05-ingestion:3f5507b                                                       0.0s
 => => unpacking to docker.io/louisec13012/g05-ingestion:3f5507b                                                    3.3s

View build details: docker-desktop://dashboard/build/desktop-linux/desktop-linux/zfbpset230dkg432ugfzzq04k
```

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm louisec13012/g05-ingestion:3f5507b
Python 3.14.6
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm --entrypoint whoami louisec13012/g05-ingestion:3f5507b
app
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm louisec13012/g05-ingestion:3f5507b -c "import pandas, numpy, pyarrow, psycopg, confluent_kafka, jsonschema; print(pandas.__version__, numpy.__version__, pyarrow.__version__, psycopg.__version__, confluent_kafka.__version__)"
3.0.6 2.5.3 25.0.1 3.3.8 2.16.1
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm --entrypoint ls louisec13012/g05-ingestion:3f5507b -la /app
total 40
drwxr-xr-x 1 root root  4096 Nov 22 19:34 .
drwxr-xr-x 1 root root  4096 Nov 22 19:37 ..
-rwxr-xr-x 1 root root  3559 Nov 22 17:32 clickstream.schema.json
-rwxr-xr-x 1 root root 10910 Nov 22 17:32 consume_clickstream.py
-rwxr-xr-x 1 root root  5137 Nov 22 17:32 extract_orders.py
-rwxr-xr-x 1 root root  3255 Nov  7 19:19 land_export.py
-rwxr-xr-x 1 root root   443 Nov 22 19:20 requirements.txt
```

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker push louisec13012/g05-ingestion:3f5507b
The push refers to repository [docker.io/louisec13012/g05-ingestion]
44136fa355b3: Mounted from louisec13012/g05-dbt
77bb653eeeca: Pushed
4b00c51e0d53: Pushed
039e6f9f9752: Pushed
29699cdf3794: Pushed
8603c0a5e324: Pushed
99462e3e4b3f: Pushed
9295633447b3: Pushed
9872ff8137b1: Pushed
2d2c57b030dd: Pushed
686095e07096: Pushed
3f5507b: digest: sha256:07923a3efa135fbc4cc4fef570a34d703bbd77aca6728b2f503aab3cd505169e size: 856
```

## Retention: the deletion run

ADR-0006: a test build gets a local tag, is never pushed, and is removed once
the real tag is pushed. `g05-dbt:test` was removed on 2026-11-22, after
`louisec13012/g05-dbt:a77856d` was pushed:

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker images g05-dbt
>> docker rmi g05-dbt:test
>> docker images g05-dbt
                                                                                                     i Info →   U  In Use
IMAGE          ID             DISK USAGE   CONTENT SIZE   EXTRA
g05-dbt:test   243d0abd0a24       1.37GB          290MB
Untagged: g05-dbt:test
Deleted: sha256:243d0abd0a24c3bf9b87bf69cd8d511823fb67afbf0bec332756ceb8c1b5d4c3
                                                                                                     i Info →   U  In Use
IMAGE   ID             DISK USAGE   CONTENT SIZE   EXTRA
```

On Docker Hub, the tags of both repositories, listed through Docker Hub's
public API on 2026-11-22. Each repository holds one tag, the one in use, with
the digest its push printed, and `latest` exists in neither. Under ADR-0006
nothing on Docker Hub is due for deletion yet: a tag goes once two newer tags
of the same image have been pushed, unless this page cites it as evidence, and
evidence tags go once the marks are published.

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> (Invoke-RestMethod "https://hub.docker.com/v2/namespaces/louisec13012/repositories/g05-dbt/tags").results | Select-Object name, digest, last_updated

name    digest                                                                  last_updated
----    ------                                                                  ------------
a77856d sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828 2026-11-22T18:33:48.88559Z


PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> (Invoke-RestMethod "https://hub.docker.com/v2/namespaces/louisec13012/repositories/g05-ingestion/tags").results | Select-Object name, digest, last_updated

name    digest                                                                  last_updated
----    ------                                                                  ------------
3f5507b sha256:07923a3efa135fbc4cc4fef570a34d703bbd77aca6728b2f503aab3cd505169e 2026-11-22T19:39:39.416708Z
```
