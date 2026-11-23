# Reproducing an image from nothing

What this page proves: the dbt runner image, deleted from the machine and
pulled back from Docker Hub by its tag, is the same image (same digest) and
runs the same job to the same result.

- **Image:** `louisec13012/g05-dbt:a77856d`, built from `transform/Dockerfile`
  at commit `a77856d` (tags and registry: ADR-0006). The tag was deleted from
  Docker Hub on 2026-11-23; its image, manifest `sha256:3848b120...`, is still
  served as the `amd64` version of `34c1620` (section "Retention").
- **Job:** `dbt build`, the whole dbt project: 14 models and 51 tests.
- **Machine:** Louise's PC, Windows with Docker Desktop (WSL 2), on
  2026-11-22. dbt prints its times in UTC; Paris is UTC+1.
- **Prompt:** the long folder path of the prompt is shortened to
  `PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5>`. Nothing else is changed in the
  transcripts, except one check of the ingestion image, typed with a mistake
  and run again at once, which is left out (section "The ingestion image"),
  and two long listings cut after their first lines, marked `[...]`.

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

| Image | Tag (commit) | Processors | Pushed | Digest | On Docker Hub |
|---|---|---|---|---|---|
| `louisec13012/g05-dbt` | `a77856d` | amd64 | 2026-11-22 | `sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828` | deleted 2026-11-23: same image as the `amd64` version of `34c1620` |
| `louisec13012/g05-ingestion` | `3f5507b` | amd64 | 2026-11-22 | `sha256:07923a3efa135fbc4cc4fef570a34d703bbd77aca6728b2f503aab3cd505169e` | deleted 2026-11-23: same image as the `amd64` version of `34c1620` |
| `louisec13012/g05-dbt` | `34c1620` | amd64, arm64 | 2026-11-22 | `sha256:d9d663b7a6e7b77ebe09354a0fb7ff06d971db177017adec3cffc714170cf90c` | in use |
| `louisec13012/g05-ingestion` | `34c1620` | amd64, arm64 | 2026-11-22 | `sha256:349e3432a7376d55cf347f7abcd3bcec43f9b5115cb5531dbd3f281c7746fef6` | in use |

The `34c1620` images are the ones in use, and the only ones left on Docker Hub
(section "Retention").

## The ingestion image: build, checks and push

`louisec13012/g05-ingestion:3f5507b`, built from `ingestion/Dockerfile` at
commit `3f5507b`: Python 3.14 and the library versions of the platform machine
(`ingestion/requirements.txt`). The checks show, in order: the Python version,
the user the jobs run as (not root), the library versions, and everything the
image holds in `/app` (no `.env`, no key). The library check was first typed
with a mistake, `confluent_kafka.version()[0]`, which printed only the first
character of its version; it was run again at once, corrected, and only that
run is shown. The push digest is the one the build printed (`exporting
manifest list`).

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

## Both processors: the images rebuilt for Apple Silicon

A tester on an Apple Silicon Mac could not pull the first images: they were
built on a Windows PC for Intel and AMD processors only (`linux/amd64`), and
Docker found no version for her `arm64` machine. Both images were rebuilt at
commit `34c1620` for both processors at once. The Dockerfiles did not change.

The `amd64` half was reused from the earlier build (`CACHED`): its manifests,
`sha256:3848b120...` for dbt and `sha256:5fb1b041...` for ingestion, are the
ones of `a77856d` and `3f5507b`, so the reproduction above holds for it. The
`arm64` half was checked on the same PC, where Docker emulates that processor
(`--platform linux/arm64`): `aarch64` is Linux's name for it.

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> git status
>> git log --oneline -1
On branch l06/images-that-reproduce
Your branch is up to date with 'origin/l06/images-that-reproduce'.

nothing to commit, working tree clean
34c1620 (HEAD -> l06/images-that-reproduce, origin/l06/images-that-reproduce) docs: architecture at L06, both jobs as images on Docker Hub, ADR-0006 and change log
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker build --platform linux/amd64,linux/arm64 -f transform/Dockerfile -t louisec13012/g05-dbt:34c1620 .
[+] Building 336.7s (23/23) FINISHED                                                                docker:desktop-linux
 => [internal] load build definition from Dockerfile                                                                0.0s
 => => transferring dockerfile: 1.78kB                                                                              0.0s
 => [linux/arm64 internal] load metadata for docker.io/library/python:3.12.12-slim-bookworm                         3.8s
 => [linux/amd64 internal] load metadata for docker.io/library/python:3.12.12-slim-bookworm                         1.1s
 => [auth] library/python:pull token for registry-1.docker.io                                                       0.0s
 => [internal] load .dockerignore                                                                                   0.0s
 => => transferring context: 1.37kB                                                                                 0.0s
 => [linux/arm64 1/8] FROM docker.io/library/python:3.12.12-slim-bookworm@sha256:593bd06efe90efa80dc4eee3948be7c0f  6.0s
 => => resolve docker.io/library/python:3.12.12-slim-bookworm@sha256:593bd06efe90efa80dc4eee3948be7c0fde4134606dd4  0.0s
 => => sha256:b00559a184b371583b8ee2b8b5705bb6f9f1d57171c482a160f674b1c5a631fc 250B / 250B                          0.2s
 => => sha256:7d7d63e37187049e51dd6c005cabc48e1f49168584d7ad8623bf2684df4dc095 13.60MB / 13.60MB                    2.3s
 => => sha256:2a131c235be7a6739f95b0703a577583b0a0d8e6bf4eea8b271f3cb0b09adb18 3.35MB / 3.35MB                      2.8s
 => => sha256:eb04ef52de3a23999fcda632f100324a4d1dbebd588b4df190c4a172bb88c603 28.12MB / 28.12MB                    4.8s
 => => extracting sha256:eb04ef52de3a23999fcda632f100324a4d1dbebd588b4df190c4a172bb88c603                           0.6s
 => => extracting sha256:2a131c235be7a6739f95b0703a577583b0a0d8e6bf4eea8b271f3cb0b09adb18                           0.1s
 => => extracting sha256:7d7d63e37187049e51dd6c005cabc48e1f49168584d7ad8623bf2684df4dc095                           0.3s
 => => extracting sha256:b00559a184b371583b8ee2b8b5705bb6f9f1d57171c482a160f674b1c5a631fc                           0.0s
 => [internal] load build context                                                                                   0.0s
 => => transferring context: 42.51kB                                                                                0.0s
 => [linux/amd64 1/8] FROM docker.io/library/python:3.12.12-slim-bookworm@sha256:593bd06efe90efa80dc4eee3948be7c0f  0.0s
 => => resolve docker.io/library/python:3.12.12-slim-bookworm@sha256:593bd06efe90efa80dc4eee3948be7c0fde4134606dd4  0.0s
 => CACHED [linux/amd64 2/8] RUN useradd --create-home --uid 10001 app                                              0.0s
 => CACHED [linux/amd64 3/8] WORKDIR /app                                                                           0.0s
 => CACHED [linux/amd64 4/8] COPY transform/requirements.txt .                                                      0.0s
 => CACHED [linux/amd64 5/8] RUN pip install --no-cache-dir -r requirements.txt                                     0.0s
 => CACHED [linux/amd64 6/8] COPY --chown=app:app transform/ transform/                                             0.0s
 => CACHED [linux/amd64 7/8] WORKDIR /app/transform                                                                 0.0s
 => CACHED [linux/amd64 8/8] RUN dbt deps                                                                           0.0s
 => [linux/arm64 2/8] RUN useradd --create-home --uid 10001 app                                                     2.2s
 => [linux/arm64 3/8] WORKDIR /app                                                                                  0.0s
 => [linux/arm64 4/8] COPY transform/requirements.txt .                                                             0.0s
 => [linux/arm64 5/8] RUN pip install --no-cache-dir -r requirements.txt                                          286.6s
 => [linux/arm64 6/8] COPY --chown=app:app transform/ transform/                                                    0.1s
 => [linux/arm64 7/8] WORKDIR /app/transform                                                                        0.0s
 => [linux/arm64 8/8] RUN dbt deps                                                                                 20.7s
 => exporting to image                                                                                             17.0s
 => => exporting layers                                                                                            16.9s
 => => exporting manifest sha256:3848b1209c5a21d7cf781a402938b58910b9c2da2b7648a324fd25f580d3efe4                   0.0s
 => => exporting config sha256:02e1052c354a9ed4e62704c01f41df5fdeee753da6bbd40e36809628f7164caa                     0.0s
 => => exporting attestation manifest sha256:10a344ed8765064459bef0883cd6456dd0858df0cb7f741ed7336243af7e3b7f       0.0s
 => => exporting manifest sha256:29d56b3bb637a4f2a19ab069f0200c01dee54cb8963e376535cfb131b9e70725                   0.0s
 => => exporting config sha256:9f758362816b7f33e547d2b8cc6f0142517c3059789966bbc33456ac859d563c                     0.0s
 => => exporting attestation manifest sha256:1dbc49ef26c1125020d4f6bf0a20b50ece85a88c7f7ee471a4b7238f8ddd2cf1       0.0s
 => => exporting manifest list sha256:d9d663b7a6e7b77ebe09354a0fb7ff06d971db177017adec3cffc714170cf90c              0.0s
 => => naming to docker.io/louisec13012/g05-dbt:34c1620                                                             0.0s
 => => unpacking to docker.io/louisec13012/g05-dbt:34c1620                                                          0.0s

View build details: docker-desktop://dashboard/build/desktop-linux/desktop-linux/u51jj3lw20acq27qbgybk7r7p
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker build --platform linux/amd64,linux/arm64 -f ingestion/Dockerfile -t louisec13012/g05-ingestion:34c1620 .
[+] Building 133.9s (19/19) FINISHED                                                                docker:desktop-linux
 => [internal] load build definition from Dockerfile                                                                0.0s
 => => transferring dockerfile: 1.65kB                                                                              0.0s
 => [linux/amd64 internal] load metadata for docker.io/library/python:3.14.6-slim-bookworm                          0.9s
 => [linux/arm64 internal] load metadata for docker.io/library/python:3.14.6-slim-bookworm                          1.2s
 => [auth] library/python:pull token for registry-1.docker.io                                                       0.0s
 => [internal] load .dockerignore                                                                                   0.0s
 => => transferring context: 1.37kB                                                                                 0.0s
 => [linux/arm64 1/6] FROM docker.io/library/python:3.14.6-slim-bookworm@sha256:4c92ffcde4dd6f1ff72a24518f49fd4990  4.8s
 => => resolve docker.io/library/python:3.14.6-slim-bookworm@sha256:4c92ffcde4dd6f1ff72a24518f49fd4990b27134987dfa  0.0s
 => => sha256:705cda3d1a9b265377301f2629f707ed28fa722f97e76bea3d6ab77604088597 249B / 249B                          0.1s
 => => sha256:f1e1847f3fc4d9bb975d9571a67761b8cfe846cfca09235cbc6b7012d7b4fc63 12.90MB / 12.90MB                    2.2s
 => => sha256:6db1859328975d9c3f6e7f9e77b547d7930e89922e788ff27b3f9dbc18c5294b 3.35MB / 3.35MB                      1.4s
 => => sha256:0f5d7465a5bb9d419f60c93d126a161286c73a1ede4a8b2e46bd5e7ad5782cc7 28.12MB / 28.12MB                    3.8s
 => => extracting sha256:0f5d7465a5bb9d419f60c93d126a161286c73a1ede4a8b2e46bd5e7ad5782cc7                           0.6s
 => => extracting sha256:6db1859328975d9c3f6e7f9e77b547d7930e89922e788ff27b3f9dbc18c5294b                           0.1s
 => => extracting sha256:f1e1847f3fc4d9bb975d9571a67761b8cfe846cfca09235cbc6b7012d7b4fc63                           0.3s
 => => extracting sha256:705cda3d1a9b265377301f2629f707ed28fa722f97e76bea3d6ab77604088597                           0.0s
 => [internal] load build context                                                                                   0.1s
 => => transferring context: 23.63kB                                                                                0.1s
 => [linux/amd64 1/6] FROM docker.io/library/python:3.14.6-slim-bookworm@sha256:4c92ffcde4dd6f1ff72a24518f49fd4990  0.0s
 => => resolve docker.io/library/python:3.14.6-slim-bookworm@sha256:4c92ffcde4dd6f1ff72a24518f49fd4990b27134987dfa  0.0s
 => CACHED [linux/amd64 2/6] WORKDIR /app                                                                           0.0s
 => CACHED [linux/amd64 3/6] COPY ingestion/requirements.txt .                                                      0.0s
 => CACHED [linux/amd64 4/6] RUN pip install --no-cache-dir -r requirements.txt                                     0.0s
 => CACHED [linux/amd64 5/6] COPY ingestion/*.py ingestion/clickstream.schema.json ./                               0.0s
 => CACHED [linux/amd64 6/6] RUN useradd --create-home --uid 10001 app                                              0.0s
 => [linux/arm64 2/6] WORKDIR /app                                                                                  0.1s
 => [linux/arm64 3/6] COPY ingestion/requirements.txt .                                                             0.0s
 => [linux/arm64 4/6] RUN pip install --no-cache-dir -r requirements.txt                                          118.6s
 => [linux/arm64 5/6] COPY ingestion/*.py ingestion/clickstream.schema.json ./                                      0.1s
 => [linux/arm64 6/6] RUN useradd --create-home --uid 10001 app                                                     0.4s
 => exporting to image                                                                                              8.4s
 => => exporting layers                                                                                             8.3s
 => => exporting manifest sha256:5fb1b0419bc7b7d5cb44ed93229419b0fc9522ddb108aefa1e07f36af1cf0de8                   0.0s
 => => exporting config sha256:a4462f35f3fe49a5725a48d6f4e46c141e318eece5290d85d2c6e5fc4027cfb0                     0.0s
 => => exporting attestation manifest sha256:f21aa7c5335fee0a1ae2cf13078bc85377f88a8c49573ad757b47828bf888566       0.0s
 => => exporting manifest sha256:a7e7a128c3318b62f80eeeef54d2355a7f09dd50a19a24092dca843e40ab7f8e                   0.0s
 => => exporting config sha256:d6d73c5aa670b0f873ece6319eea5802a6eedba48fabb88ce1f5e63f027da000                     0.0s
 => => exporting attestation manifest sha256:b25fc8140702b81741a478b387206c9d49462294f330d56441bac3aef60efacf       0.0s
 => => exporting manifest list sha256:349e3432a7376d55cf347f7abcd3bcec43f9b5115cb5531dbd3f281c7746fef6              0.0s
 => => naming to docker.io/louisec13012/g05-ingestion:34c1620                                                       0.0s
 => => unpacking to docker.io/louisec13012/g05-ingestion:34c1620                                                    0.0s

View build details: docker-desktop://dashboard/build/desktop-linux/desktop-linux/dyf8jogb7bidwffmjz304cqdi
```

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm --platform linux/arm64 louisec13012/g05-ingestion:34c1620 -c "import platform, pandas, numpy, pyarrow, psycopg, confluent_kafka, jsonschema; print(platform.machine(), pandas.__version__, numpy.__version__, pyarrow.__version__, psycopg.__version__, confluent_kafka.__version__)"
aarch64 3.0.6 2.5.3 25.0.1 3.3.8 2.16.1
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm --platform linux/arm64 --entrypoint whoami louisec13012/g05-ingestion:34c1620
app
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm --platform linux/arm64 louisec13012/g05-dbt:34c1620 ls --resource-type model
20:30:33  Running with dbt=1.12.7
20:30:41  Registered adapter: bigquery=1.12.4
20:30:42  Unable to do partial parsing because saved manifest not found. Starting full parse.
20:31:04  Found 14 models, 1 analysis, 51 data tests, 7 sources, 679 macros
marketplace.marts.dim_date
marketplace.marts.dim_product
marketplace.marts.fct_daily_demand
marketplace.marts.fct_order_items
marketplace.intermediate.int_customer_country
marketplace.intermediate.int_orders_without_twins
marketplace.intermediate.int_product_ratings
marketplace.staging.stg_customer_shipping
marketplace.staging.stg_order_items
marketplace.staging.stg_orders
marketplace.staging.stg_product_reviews
marketplace.staging.stg_products
marketplace.staging.stg_reviews
marketplace.staging.stg_shipping_details
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm --platform linux/arm64 --entrypoint whoami louisec13012/g05-dbt:34c1620
app
```

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker push louisec13012/g05-dbt:34c1620
The push refers to repository [docker.io/louisec13012/g05-dbt]
f481edcdf4cd: Pushed
44136fa355b3: Already exists
a93a30baae1c: Pushed
84a2afebaf4d: Layer already exists
2e8ff2a71e95: Layer already exists
f9f25941dc13: Layer already exists
dbeb2af0e7bd: Layer already exists
53c31e8b9c29: Layer already exists
2ad90ee71b19: Layer already exists
9f26d91311bc: Layer already exists
a46d93cc7879: Layer already exists
7dd8fbd236ad: Layer already exists
4f4fb700ef54: Layer already exists
8da4eb8ecb31: Layer already exists
eb04ef52de3a: Pushed
2a131c235be7: Pushed
7d7d63e37187: Pushed
b00559a184b3: Pushed
4ba097f158be: Pushed
036081a6f416: Pushed
38add8a81cfc: Pushed
b2a1c641164a: Pushed
06b271dd399a: Pushed
d1c4df98f46a: Pushed
34c1620: digest: sha256:d9d663b7a6e7b77ebe09354a0fb7ff06d971db177017adec3cffc714170cf90c size: 1609
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker push louisec13012/g05-ingestion:34c1620
The push refers to repository [docker.io/louisec13012/g05-ingestion]
ee98d210e297: Pushed
44136fa355b3: Already exists
0a5ebd0c76bc: Pushed
039e6f9f9752: Layer already exists
77bb653eeeca: Layer already exists
29699cdf3794: Layer already exists
8603c0a5e324: Layer already exists
99462e3e4b3f: Layer already exists
9295633447b3: Layer already exists
686095e07096: Layer already exists
9872ff8137b1: Layer already exists
2d2c57b030dd: Layer already exists
0f5d7465a5bb: Pushed
6db185932897: Pushed
f1e1847f3fc4: Pushed
705cda3d1a9b: Pushed
433e35e8f307: Pushed
39e82201e651: Pushed
8b13b753f86b: Pushed
0903227fda28: Pushed
f9d6af2ebb53: Pushed
34c1620: digest: sha256:349e3432a7376d55cf347f7abcd3bcec43f9b5115cb5531dbd3f281c7746fef6 size: 1609
```

What Docker Hub now holds under each tag: one version per processor, and two
`unknown/unknown` entries that carry build metadata.

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker buildx imagetools inspect louisec13012/g05-dbt:34c1620
Name:      docker.io/louisec13012/g05-dbt:34c1620
MediaType: application/vnd.oci.image.index.v1+json
Digest:    sha256:d9d663b7a6e7b77ebe09354a0fb7ff06d971db177017adec3cffc714170cf90c

Manifests:
  Name:        docker.io/louisec13012/g05-dbt:34c1620@sha256:3848b1209c5a21d7cf781a402938b58910b9c2da2b7648a324fd25f580d3efe4
  MediaType:   application/vnd.oci.image.manifest.v1+json
  Platform:    linux/amd64

  Name:        docker.io/louisec13012/g05-dbt:34c1620@sha256:29d56b3bb637a4f2a19ab069f0200c01dee54cb8963e376535cfb131b9e70725
  MediaType:   application/vnd.oci.image.manifest.v1+json
  Platform:    linux/arm64

  Name:        docker.io/louisec13012/g05-dbt:34c1620@sha256:10a344ed8765064459bef0883cd6456dd0858df0cb7f741ed7336243af7e3b7f
  MediaType:   application/vnd.oci.image.manifest.v1+json
  Platform:    unknown/unknown
  Annotations:
    vnd.docker.reference.digest: sha256:3848b1209c5a21d7cf781a402938b58910b9c2da2b7648a324fd25f580d3efe4
    vnd.docker.reference.type:   attestation-manifest

  Name:        docker.io/louisec13012/g05-dbt:34c1620@sha256:1dbc49ef26c1125020d4f6bf0a20b50ece85a88c7f7ee471a4b7238f8ddd2cf1
  MediaType:   application/vnd.oci.image.manifest.v1+json
  Platform:    unknown/unknown
  Annotations:
    vnd.docker.reference.digest: sha256:29d56b3bb637a4f2a19ab069f0200c01dee54cb8963e376535cfb131b9e70725
    vnd.docker.reference.type:   attestation-manifest
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker buildx imagetools inspect louisec13012/g05-ingestion:34c1620
Name:      docker.io/louisec13012/g05-ingestion:34c1620
MediaType: application/vnd.oci.image.index.v1+json
Digest:    sha256:349e3432a7376d55cf347f7abcd3bcec43f9b5115cb5531dbd3f281c7746fef6

Manifests:
  Name:        docker.io/louisec13012/g05-ingestion:34c1620@sha256:5fb1b0419bc7b7d5cb44ed93229419b0fc9522ddb108aefa1e07f36af1cf0de8
  MediaType:   application/vnd.oci.image.manifest.v1+json
  Platform:    linux/amd64

  Name:        docker.io/louisec13012/g05-ingestion:34c1620@sha256:a7e7a128c3318b62f80eeeef54d2355a7f09dd50a19a24092dca843e40ab7f8e
  MediaType:   application/vnd.oci.image.manifest.v1+json
  Platform:    linux/arm64

  Name:        docker.io/louisec13012/g05-ingestion:34c1620@sha256:f21aa7c5335fee0a1ae2cf13078bc85377f88a8c49573ad757b47828bf888566
  MediaType:   application/vnd.oci.image.manifest.v1+json
  Platform:    unknown/unknown
  Annotations:
    vnd.docker.reference.type:   attestation-manifest
    vnd.docker.reference.digest: sha256:5fb1b0419bc7b7d5cb44ed93229419b0fc9522ddb108aefa1e07f36af1cf0de8

  Name:        docker.io/louisec13012/g05-ingestion:34c1620@sha256:b25fc8140702b81741a478b387206c9d49462294f330d56441bac3aef60efacf
  MediaType:   application/vnd.oci.image.manifest.v1+json
  Platform:    unknown/unknown
  Annotations:
    vnd.docker.reference.digest: sha256:a7e7a128c3318b62f80eeeef54d2355a7f09dd50a19a24092dca843e40ab7f8e
    vnd.docker.reference.type:   attestation-manifest
```

## Tested on another machine

Carla Chaume, outside group 5, followed steps 1 and 2 of the README section on
her own Mac (Apple Silicon, `arm64`) on 2026-11-22, from a message holding only
those instructions. Her prompt is shortened to `%`.

**First attempt, images `a77856d` and `3f5507b`.** She stopped at the first
command: no version of the images for her processor. To go on, she added
`--platform linux/amd64`, which makes her Mac emulate an Intel processor; every
check then gave the expected output, and both digests she pulled are the ones
pushed from Louise's PC (`07923a3e...`, `e01c6a4e...`). This attempt is what
led to the rebuild for both processors (section above).

```text
% docker pull louisec13012/g05-ingestion:3f5507b
Error response from daemon: no matching manifest for linux/arm64/v8 in the manifest list entries: no match for platform in manifest: not found
% docker pull louisec13012/g05-dbt:a77856d
Error response from daemon: no matching manifest for linux/arm64/v8 in the manifest list entries: no match for platform in manifest: not found
% docker run --rm louisec13012/g05-ingestion:3f5507b
Unable to find image 'louisec13012/g05-ingestion:3f5507b' locally
docker: Error response from daemon: no matching manifest for linux/arm64/v8 in the manifest list entries: no match for platform in manifest: not found

Run 'docker run --help' for more information

What's next:
  Debug this container error with Gordon → docker ai "help me fix this container error"
% docker run --rm louisec13012/g05-ingestion:3f5507b land_export.py --help
Unable to find image 'louisec13012/g05-ingestion:3f5507b' locally
docker: Error response from daemon: no matching manifest for linux/arm64/v8 in the manifest list entries: no match for platform in manifest: not found

Run 'docker run --help' for more information

What's next:
  Debug this container error with Gordon → docker ai "help me fix this container error"
% docker pull --platform linux/amd64 louisec13012/g05-ingestion:3f5507b
3f5507b: Pulling from louisec13012/g05-ingestion
039e6f9f9752: Pull complete
2d2c57b030dd: Pull complete
77bb653eeeca: Pull complete
29699cdf3794: Pull complete
8603c0a5e324: Pull complete
9872ff8137b1: Pull complete
686095e07096: Pull complete
99462e3e4b3f: Pull complete
9295633447b3: Pull complete
44136fa355b3: Already exists
4b00c51e0d53: Download complete
Digest: sha256:07923a3efa135fbc4cc4fef570a34d703bbd77aca6728b2f503aab3cd505169e
Status: Downloaded newer image for louisec13012/g05-ingestion:3f5507b
docker.io/louisec13012/g05-ingestion:3f5507b
% docker pull --platform linux/amd64 louisec13012/g05-dbt:a77856d
a77856d: Pulling from louisec13012/g05-dbt
8da4eb8ecb31: Pull complete
a46d93cc7879: Pull complete
53c31e8b9c29: Pull complete
7dd8fbd236ad: Pull complete
9f26d91311bc: Pull complete
2ad90ee71b19: Pull complete
4f4fb700ef54: Pull complete
44136fa355b3: Already exists
287ea349504e: Download complete
Digest: sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828
Status: Downloaded newer image for louisec13012/g05-dbt:a77856d
docker.io/louisec13012/g05-dbt:a77856d
% docker run --rm --platform linux/amd64 louisec13012/g05-ingestion:3f5507b
Python 3.14.6
% docker run --rm --platform linux/amd64 louisec13012/g05-ingestion:3f5507b land_export.py --help
usage: land_export.py [-h] src out

positional arguments:
 src      folder with the legacy CSV files
 out      local output folder

options:
 -h, --help show this help message and exit
% docker run --rm --platform linux/amd64 louisec13012/g05-dbt:a77856d
Core:
 - installed: 1.12.7
 - latest: 1.12.7 - Up to date!

Plugins:
 - bigquery: 1.12.4 - Up to date!



20:26:53 dbt v2 is available, and is the default for new installations. This is dbt Core v1.
      New project - install v2: https://docs.getdbt.com/docs/local/install-dbt?utm_source=dbt-cli
      Existing v1 project - upgrade guide: https://docs.getdbt.com/docs/dbt-versions/dbt-upgrade/upgrading-to-v2?utm_source=dbt-cli
% docker run --rm --platform linux/amd64 louisec13012/g05-dbt:a77856d ls --resource-type model
20:27:09 Running with dbt=1.12.7
20:27:12 Registered adapter: bigquery=1.12.4
20:27:13 Unable to do partial parsing because saved manifest not found. Starting full parse.
20:27:22 Found 14 models, 1 analysis, 51 data tests, 7 sources, 679 macros
marketplace.marts.dim_date
marketplace.marts.dim_product
marketplace.marts.fct_daily_demand
marketplace.marts.fct_order_items
marketplace.intermediate.int_customer_country
marketplace.intermediate.int_orders_without_twins
marketplace.intermediate.int_product_ratings
marketplace.staging.stg_customer_shipping
marketplace.staging.stg_order_items
marketplace.staging.stg_orders
marketplace.staging.stg_product_reviews
marketplace.staging.stg_products
marketplace.staging.stg_reviews
marketplace.staging.stg_shipping_details
```

**Between the two attempts**, we fixed what she found: both images were
rebuilt for both processors, under a new tag, `34c1620` (section above). We
sent her the same instructions with the new tag, and asked her to type the
commands exactly as written, with no workaround of her own.

**Second attempt, images `34c1620`, commands exactly as written.** Every
command worked at the first try, on her processor, with no emulation; both
digests are the ones pushed (`349e3432...`, `d9d663b7...`).

```text
% docker pull louisec13012/g05-ingestion:34c1620
34c1620: Pulling from louisec13012/g05-ingestion
0f5d7465a5bb: Pull complete
f1e1847f3fc4: Pull complete
6db185932897: Pull complete
705cda3d1a9b: Pull complete
433e35e8f307: Pull complete
f9d6af2ebb53: Pull complete
39e82201e651: Pull complete
8b13b753f86b: Pull complete
0903227fda28: Pull complete
44136fa355b3: Already exists
ee98d210e297: Download complete
Digest: sha256:349e3432a7376d55cf347f7abcd3bcec43f9b5115cb5531dbd3f281c7746fef6
Status: Downloaded newer image for louisec13012/g05-ingestion:34c1620
docker.io/louisec13012/g05-ingestion:34c1620
% docker pull louisec13012/g05-dbt:34c1620
34c1620: Pulling from louisec13012/g05-dbt
44136fa355b3: Already exists
036081a6f416: Pull complete

38add8a81cfc: Pull complete
4ba097f158be: Pull complete
b2a1c641164a: Pull complete
d1c4df98f46a: Pull complete
06b271dd399a: Pull complete
4f4fb700ef54: Pull complete
f481edcdf4cd: Download complete
Digest: sha256:d9d663b7a6e7b77ebe09354a0fb7ff06d971db177017adec3cffc714170cf90c
Status: Downloaded newer image for louisec13012/g05-dbt:34c1620
docker.io/louisec13012/g05-dbt:34c1620
% docker run --rm louisec13012/g05-ingestion:34c1620
Python 3.14.6
% docker run --rm louisec13012/g05-ingestion:34c1620 land_export.py --help
usage: land_export.py [-h] src out

positional arguments:
 src      folder with the legacy CSV files
 out      local output folder

options:
 -h, --help show this help message and exit
% docker run --rm louisec13012/g05-dbt:34c1620
Core:
 - installed: 1.12.7
 - latest: 1.12.7 - Up to date!

Plugins:
 - bigquery: 1.12.4 - Up to date!


20:50:31 dbt v2 is available, and is the default for new installations. This is dbt Core v1.
      New project - install v2: https://docs.getdbt.com/docs/local/install-dbt?utm_source=dbt-cli
      Existing v1 project - upgrade guide: https://docs.getdbt.com/docs/dbt-versions/dbt-upgrade/upgrading-to-v2?utm_source=dbt-cli
% docker run --rm louisec13012/g05-dbt:34c1620 ls --resource-type model
20:50:41 Running with dbt=1.12.7
20:50:43 Registered adapter: bigquery=1.12.4
20:50:43 Unable to do partial parsing because saved manifest not found. Starting full parse.
20:50:46 Found 14 models, 1 analysis, 51 data tests, 7 sources, 679 macros
marketplace.marts.dim_date
marketplace.marts.dim_product
marketplace.marts.fct_daily_demand
marketplace.marts.fct_order_items
marketplace.intermediate.int_customer_country
marketplace.intermediate.int_orders_without_twins
marketplace.intermediate.int_product_ratings
marketplace.staging.stg_customer_shipping
marketplace.staging.stg_order_items
marketplace.staging.stg_orders
marketplace.staging.stg_product_reviews
marketplace.staging.stg_products
marketplace.staging.stg_reviews
marketplace.staging.stg_shipping_details
```

## After the review: base images and libraries pinned in the Dockerfiles

The review of this branch asked for two more pins. The base images were named
by tag only, and Docker republishes official images under the same tag when
Debian gets fixes: the Dockerfiles now name them by digest as well. And only
the libraries the jobs ask for were pinned, not the libraries those depend on:
`ingestion/constraints.txt` and `transform/constraints.txt` now fix the version
of every library in each image, and the Dockerfiles install within them.

Both pins come from the images in use, which therefore did not need a rebuild.
The digests are the ones the builds of `34c1620` resolved (`593bd06e...` for
dbt, `4c92ffcd...` for ingestion, in the build transcripts above), and the
constraints files are the `pip freeze` of those two images, the same on `amd64`
and on `arm64`. A test build from the corrected Dockerfiles, never pushed and
deleted afterwards, installed exactly the same libraries: its `pip freeze`
below matches the constraints files line for line.

The digest of each base image, first lines of the listing:

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker buildx imagetools inspect python:3.12.12-slim-bookworm
Name:      docker.io/library/python:3.12.12-slim-bookworm
MediaType: application/vnd.oci.image.index.v1+json
Digest:    sha256:593bd06efe90efa80dc4eee3948be7c0fde4134606dd40d8dd8dbcade98e669c
[...]
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker buildx imagetools inspect python:3.14.6-slim-bookworm
Name:      docker.io/library/python:3.14.6-slim-bookworm
MediaType: application/vnd.oci.image.index.v1+json
Digest:    sha256:4c92ffcde4dd6f1ff72a24518f49fd4990b27134987dfa31a733badde66df9f8
[...]
```

The test builds, from the corrected Dockerfiles:

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker build -f ingestion/Dockerfile -t g05-ingestion:test .
[+] Building 34.8s (12/12) FINISHED                                                                 docker:desktop-linux
 => [internal] load build definition from Dockerfile                                                                0.0s
 => => transferring dockerfile: 2.05kB                                                                              0.0s
 => [internal] load metadata for docker.io/library/python:3.14.6-slim-bookworm@sha256:4c92ffcde4dd6f1ff72a24518f49  1.2s
 => [auth] library/python:pull token for registry-1.docker.io                                                       0.0s
 => [internal] load .dockerignore                                                                                   0.0s
 => => transferring context: 1.45kB                                                                                 0.0s
 => [1/6] FROM docker.io/library/python:3.14.6-slim-bookworm@sha256:4c92ffcde4dd6f1ff72a24518f49fd4990b27134987dfa  0.0s
 => => resolve docker.io/library/python:3.14.6-slim-bookworm@sha256:4c92ffcde4dd6f1ff72a24518f49fd4990b27134987dfa  0.0s
 => [internal] load build context                                                                                   0.1s
 => => transferring context: 1.75kB                                                                                 0.1s
 => CACHED [2/6] WORKDIR /app                                                                                       0.0s
 => [3/6] COPY ingestion/requirements.txt ingestion/constraints.txt ./                                              0.0s
 => [4/6] RUN pip install --no-cache-dir -r requirements.txt -c constraints.txt                                    19.4s
 => [5/6] COPY ingestion/*.py ingestion/clickstream.schema.json ./                                                  0.1s
 => [6/6] RUN useradd --create-home --uid 10001 app                                                                 0.2s
 => exporting to image                                                                                             13.6s
 => => exporting layers                                                                                            11.4s
 => => exporting manifest sha256:941d4ccc3de330b3d61da93f2ce4d2668870c92b80d417616bf4fd1c195e6622                   0.0s
 => => exporting config sha256:9e208db575ee454b546bfaf5a3a3330bd98c8f9188bdd9bdc840ef4dbfdc9133                     0.0s
 => => exporting attestation manifest sha256:ed86f2b59c4b1cf3e8443ba227cbd9c923d606090ba4c3ad2dc944c9fc509aa1       0.0s
 => => exporting manifest list sha256:a46a63b013fdd65a9ad34661bd1dba508d9776fab939cb22cb55d5b01b02748b              0.0s
 => => naming to docker.io/library/g05-ingestion:test                                                               0.0s
 => => unpacking to docker.io/library/g05-ingestion:test                                                            2.2s

View build details: docker-desktop://dashboard/build/desktop-linux/desktop-linux/4pu45qt8j3mdj9hrchboai1b4
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker build -f transform/Dockerfile -t g05-dbt:test .
[+] Building 75.2s (13/13) FINISHED                                                                 docker:desktop-linux
 => [internal] load build definition from Dockerfile                                                                0.0s
 => => transferring dockerfile: 2.28kB                                                                              0.0s
 => [internal] load metadata for docker.io/library/python:3.12.12-slim-bookworm@sha256:593bd06efe90efa80dc4eee3948  0.0s
 => [internal] load .dockerignore                                                                                   0.0s
 => => transferring context: 1.45kB                                                                                 0.0s
 => [1/8] FROM docker.io/library/python:3.12.12-slim-bookworm@sha256:593bd06efe90efa80dc4eee3948be7c0fde4134606dd4  0.0s
 => => resolve docker.io/library/python:3.12.12-slim-bookworm@sha256:593bd06efe90efa80dc4eee3948be7c0fde4134606dd4  0.0s
 => [internal] load build context                                                                                   0.0s
 => => transferring context: 45.64kB                                                                                0.0s
 => CACHED [2/8] RUN useradd --create-home --uid 10001 app                                                          0.0s
 => CACHED [3/8] WORKDIR /app                                                                                       0.0s
 => [4/8] COPY transform/requirements.txt transform/constraints.txt ./                                              0.0s
 => [5/8] RUN pip install --no-cache-dir -r requirements.txt -c constraints.txt                                    43.7s
 => [6/8] COPY --chown=app:app transform/ transform/                                                                0.1s
 => [7/8] WORKDIR /app/transform                                                                                    0.0s
 => [8/8] RUN dbt deps                                                                                              3.1s
 => exporting to image                                                                                             28.0s
 => => exporting layers                                                                                            22.2s
 => => exporting manifest sha256:43b6ad4d6a18009fb626bb6772dc26547f4ddab53437ff1f38c716e834633847                   0.0s
 => => exporting config sha256:da889aea231faeb7e75221702a281cfc3714cd2ca78d212f2a5a45d6f623ae51                     0.0s
 => => exporting attestation manifest sha256:ef0810f6a49e19cc97b9940650321083de37ba77da3527f2358431a530ed64d5       0.0s
 => => exporting manifest list sha256:6d5562f5567820fa5524c69d311bcfbccbb4204da7dd354b26317552f1288513              0.0s
 => => naming to docker.io/library/g05-dbt:test                                                                     0.0s
 => => unpacking to docker.io/library/g05-dbt:test                                                                  5.7s

View build details: docker-desktop://dashboard/build/desktop-linux/desktop-linux/u3an5tat9t7didd9ur7fuhag0
```

The libraries in each test image:

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm --entrypoint pip g05-ingestion:test freeze
arrow==1.4.0
attrs==26.1.0
certifi==2026.11.20
cffi==2.1.1
charset-normalizer==3.5.2
confluent-kafka==2.16.1
cryptography==50.0.2
fqdn==1.6.0
google-api-core==2.44.0
google-auth==2.63.1
google-cloud-core==2.8.0
google-cloud-storage==3.17.1
google-crc32c==1.9.0
google-resumable-media==2.11.0
googleapis-common-protos==1.76.0
idna==3.20
isoduration==20.11.0
jsonpointer==3.12
jsonschema==4.26.0
jsonschema-specifications==2025.9.1
lark==1.3.1
numpy==2.5.3
opentelemetry-api==1.45.2
pandas==3.0.6
proto-plus==1.29.0
protobuf==7.36.2
psycopg==3.3.8
psycopg-binary==3.3.8
pyarrow==25.0.1
pyasn1==0.6.5
pyasn1_modules==0.4.2
pycparser==3.12
python-dateutil==4.0.0
python-dotenv==1.2.4
referencing==0.37.0
requests==2.34.2
rfc3339-validator==0.1.4
rfc3986-validator==0.1.1
rfc3987-syntax==1.1.0
rpds-py==2026.9.1
six==1.17.0
typing_extensions==4.16.0
tzdata==2026.6
uri-template==1.3.0
urllib3==2.8.0
webcolors==25.10.0
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker run --rm --entrypoint pip g05-dbt:test freeze
agate==1.9.1
annotated-types==0.8.0
anyio==4.16.0
attrs==26.1.0
babel==2.18.0
certifi==2026.11.20
cffi==2.1.1
charset-normalizer==3.5.2
click==8.5.1
colorama==0.4.6
cryptography==50.0.2
daff==1.4.2
db-dtypes==1.9.0
dbt-adapters==1.24.6
dbt-bigquery==1.12.4
dbt-common==1.39.0
dbt-core==1.12.7
dbt-core-experimental-parser==2.0.11
dbt-extractor==0.6.0
dbt-protos==1.0.615
deepdiff==8.6.2
distro==1.9.0
docstring_parser==0.18.0
fastjsonschema==2.22.3
google-api-core==2.44.0
google-auth==2.63.1
google-auth-oauthlib==1.5.0
google-cloud-aiplatform==2.10.0
google-cloud-bigquery==3.47.0
google-cloud-core==2.8.0
google-cloud-dataproc==5.32.0
google-cloud-resource-manager==1.19.0
google-cloud-storage==3.17.1
google-crc32c==1.9.0
google-genai==2.34.0
google-resumable-media==2.11.0
googleapis-common-protos==1.76.0
grpc-google-iam-v1==0.14.6
grpcio==1.85.3
grpcio-status==1.85.3
h11==0.16.0
httpcore==1.0.9
httpx==0.28.1
idna==3.20
importlib_metadata==10.2.0
isodate==0.7.2
Jinja2==3.1.6
jsonschema==4.26.0
jsonschema-specifications==2025.9.1
jupyter_core==5.9.1
lazy-importer==0.1.0
leather==0.4.1
MarkupSafe==3.0.4
mashumaro==3.17
metricflow==0.214.0
more-itertools==10.8.0
msgpack==1.2.4
nbformat==5.11.1
networkx==3.7
numpy==2.5.5
oauthlib==4.0.1
opentelemetry-api==1.45.2
orderly-set==5.5.0
packaging==26.3
pandas==3.1.1
pandas-gbq==0.35.4
parsedatetime==2.6
pathspec==1.0.4
platformdirs==4.14.8
proto-plus==1.29.0
protobuf==6.33.6
psutil==7.2.2
pyarrow==26.0.1
pyasn1==0.6.5
pyasn1_modules==0.4.2
pycparser==3.12
pydantic==2.14.4
pydantic_core==2.50.5
pydata-google-auth==1.9.1
python-dateutil==2.9.0.post0
python-dotenv==1.2.4
python-slugify==9.2.0
pytimeparse==1.1.10
pytz==2026.6
PyYAML==6.0.4
RapidFuzz==3.14.6
referencing==0.37.0
requests==2.34.2
requests-oauthlib==2.0.0
rpds-py==2026.9.1
setuptools==84.2.1
six==1.17.0
sniffio==1.3.1
snowplow-tracker==1.1.0
sqlglot==30.33.0
sqlparse==0.6.1
tabulate==0.10.0
tenacity==9.1.4
text-unidecode==1.3
traitlets==5.16.1
typing-inspection==0.4.5
typing_extensions==4.16.0
urllib3==2.8.0
websockets==17.4
zipp==4.1.2
```

The test images deleted, as ADR-0006 requires of test builds:

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker rmi g05-ingestion:test g05-dbt:test
Untagged: g05-ingestion:test
Deleted: sha256:a46a63b013fdd65a9ad34661bd1dba508d9776fab939cb22cb55d5b01b02748b
Untagged: g05-dbt:test
Deleted: sha256:6d5562f5567820fa5524c69d311bcfbccbb4204da7dd354b26317552f1288513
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
public API on 2026-11-22, before the rebuild for both processors. Each
repository held one tag, with the digest its push printed, and `latest` exists
in neither. The rebuild then added `34c1620` to each (Pushes), and the earlier
tags were deleted the next day (below).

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

On Louise's PC, after the rebuild, the same rule for local copies ("only the
images in use are kept"): the earlier tags removed with `docker rmi`, which
removes the local copy only; Docker Hub still held them that day. Her prompt
is shortened to
`PS C:\...>`.

```text
PS C:\...> docker images --filter "reference=louisec13012/*"
                                                                                                    i Info →   U  In Use
IMAGE                                ID             DISK USAGE   CONTENT SIZE   EXTRA
louisec13012/g05-dbt:34c1620         d9d663b7a6e7        2.7GB          570MB
louisec13012/g05-dbt:a77856d         e01c6a4e8802       1.37GB          290MB
louisec13012/g05-ingestion:34c1620   349e3432a737       1.43GB          322MB
louisec13012/g05-ingestion:3f5507b   07923a3efa13        705MB          162MB
PS C:\...> docker rmi louisec13012/g05-dbt:a77856d louisec13012/g05-ingestion:3f5507b
Untagged: louisec13012/g05-dbt:a77856d
Deleted: sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828
Untagged: louisec13012/g05-ingestion:3f5507b
Deleted: sha256:07923a3efa135fbc4cc4fef570a34d703bbd77aca6728b2f503aab3cd505169e
PS C:\...> docker images --filter "reference=louisec13012/*"
                                                                                                    i Info →   U  In Use
IMAGE                                ID             DISK USAGE   CONTENT SIZE   EXTRA
louisec13012/g05-dbt:34c1620         d9d663b7a6e7        2.7GB          570MB
louisec13012/g05-ingestion:34c1620   349e3432a737       1.43GB          322MB
```

On Docker Hub, on 2026-11-23, the superseded tags deleted. ADR-0006 deletes at
once a tag whose content is entirely in a newer tag: `a77856d` and `3f5507b`
hold a single version, `amd64`, and it is the one inside `34c1620` (manifests
`sha256:3848b120...` for dbt and `sha256:5fb1b041...` for ingestion, in the
section "Both processors"). Going back to them would run the same image.

The tags before the deletion, through Docker Hub's public API:

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> (Invoke-RestMethod "https://hub.docker.com/v2/namespaces/louisec13012/repositories/g05-dbt/tags").results | Select-Object name, digest, last_updated

name    digest                                                                  last_updated
----    ------                                                                  ------------
34c1620 sha256:d9d663b7a6e7b77ebe09354a0fb7ff06d971db177017adec3cffc714170cf90c 2026-11-22T20:33:07.210538Z
a77856d sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828 2026-11-22T18:33:48.88559Z


PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> (Invoke-RestMethod "https://hub.docker.com/v2/namespaces/louisec13012/repositories/g05-ingestion/tags").results | Select-Object name, digest, last_updated

name    digest                                                                  last_updated
----    ------                                                                  ------------
34c1620 sha256:349e3432a7376d55cf347f7abcd3bcec43f9b5115cb5531dbd3f281c7746fef6 2026-11-22T20:35:23.301623Z
3f5507b sha256:07923a3efa135fbc4cc4fef570a34d703bbd77aca6728b2f503aab3cd505169e 2026-11-22T19:39:39.416708Z

```

The two tags were then deleted in Docker Hub's web interface (Tags tab of each
repository, which the brief allows for Docker Hub). The tags after the
deletion:

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> (Invoke-RestMethod "https://hub.docker.com/v2/namespaces/louisec13012/repositories/g05-dbt/tags").results | Select-Object name, digest, last_updated

name    digest                                                                  last_updated
----    ------                                                                  ------------
34c1620 sha256:d9d663b7a6e7b77ebe09354a0fb7ff06d971db177017adec3cffc714170cf90c 2026-11-22T20:33:07.210538Z


PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> (Invoke-RestMethod "https://hub.docker.com/v2/namespaces/louisec13012/repositories/g05-ingestion/tags").results | Select-Object name, digest, last_updated

name    digest                                                                  last_updated
----    ------                                                                  ------------
34c1620 sha256:349e3432a7376d55cf347f7abcd3bcec43f9b5115cb5531dbd3f281c7746fef6 2026-11-22T20:35:23.301623Z


```

And the proof that no image was lost: both `amd64` manifests are still served,
as part of `34c1620`.

```text
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker buildx imagetools inspect louisec13012/g05-dbt@sha256:3848b1209c5a21d7cf781a402938b58910b9c2da2b7648a324fd25f580d3efe4

Name:      docker.io/louisec13012/g05-dbt@sha256:3848b1209c5a21d7cf781a402938b58910b9c2da2b7648a324fd25f580d3efe4
MediaType: application/vnd.oci.image.manifest.v1+json
Digest:    sha256:3848b1209c5a21d7cf781a402938b58910b9c2da2b7648a324fd25f580d3efe4
PS C:\...\de-PAR-M2-2627-S1-INT-A-1-gr5> docker buildx imagetools inspect louisec13012/g05-ingestion@sha256:5fb1b0419bc7b7d5cb44ed93229419b0fc9522ddb108aefa1e07f36af1cf0de8
Name:      docker.io/louisec13012/g05-ingestion@sha256:5fb1b0419bc7b7d5cb44ed93229419b0fc9522ddb108aefa1e07f36af1cf0de8
MediaType: application/vnd.oci.image.manifest.v1+json
Digest:    sha256:5fb1b0419bc7b7d5cb44ed93229419b0fc9522ddb108aefa1e07f36af1cf0de8
```
