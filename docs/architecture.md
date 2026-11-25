# Architecture

> Update this page at the end of every lesson. It is the diagram you present at
> the oral defence.

## Context

Albert's Marketplace sells beauty products from independent sellers to
customers in six EU countries. Its only data store is the shop's PostgreSQL
database: analysts query it directly, a nightly CSV copies it whole (secrets
included), and their revenue figures disagree because the order history
contains duplicates. The ML team now needs units sold per product, per country, per day,
clean and tested, once a day. The platform must deliver that within a student
budget on Google Cloud, without ever copying passwords or card data, and in
line with the GDPR.

## Target architecture

Status at L08: **bronze is built and fed by three roads**: a connector, a
hand-written extractor and a stream consumer. **The working set is loaded into
native BigQuery tables** (`g05_warehouse`), partitioned by day, with a
materialised view for daily demand and a cap on every query
([warehouse-tuning.md](warehouse-tuning.md)). **Silver and gold are built by
dbt** (`transform/`): views in `g05_silver`, one row per key with each defect
fixed in one place (the twin orders of the history included), and a star
schema of tables in `g05_gold`, checked by 51 tests on every build ([acceptance-criteria.md](acceptance-criteria.md),
[lineage.md](lineage.md)). Every other box is planned and names the lesson that
builds it. The L02 hand landing (`land_export.py`) was a
one-off: its files stay in `bronze/<table>/`. **Both jobs are packaged as
images** on Docker Hub (L06), pinned and tagged by commit, and the dbt image
was reproduced from nothing ([reproduce.md](reproduce.md)). **Airflow runs
them every day at 06:00 UTC** (L07): one DAG lands the previous day of orders,
checks that Airbyte has delivered, then builds silver and gold with
`dbt build` as the quality gate; every task replaces what it writes, so any
day can be re-run ([orchestration.md](orchestration.md)). **The bucket and the four datasets are
declared in Terraform** (`infra/terraform/`, L08), adopted as they were
rather than recreated: `terraform plan` prints `No changes`, and the state
is shared in a versioned bucket ([infra.md](infra.md)).

```mermaid
flowchart LR
  subgraph sources[Source systems: company stack]
    pg[(PostgreSQL<br/>marketplace)]
    kafka[[Kafka<br/>clickstream]]
  end

  subgraph ingestion[Ingestion, L03, on one platform machine: Dhia's Mac]
    airbyte[Airbyte connector, every 24 h<br/>7 tables: incremental, id cursor<br/>customer, product: full daily snapshot]
    extract[extract_orders.py<br/>one day per run, one file per day<br/>run by Airflow, L07]
    consume[consume_clickstream.py<br/>JSON Schema check, at-least-once]
  end

  subgraph gcs[Cloud Storage, europe-west1]
    bronze[(Bronze<br/>gs://data-engineering-i1-g05/bronze<br/>Parquet, snappy, dt= by day<br/>except the connector: one file per sync<br/>Standard, cooling to Archive)]
  end

  subgraph bq[BigQuery, europe-west1]
    ext[g05_bronze<br/>external tables over the bucket<br/>L02 landing, Airbyte road]
    wh[(g05_warehouse, L04<br/>orders, order_items, product: native,<br/>partitioned by day, duplicates kept<br/>mv_daily_demand<br/>capped at 50 MiB per query)]
    silver[(g05_silver, L05<br/>dbt views: staging, intermediate<br/>one row per key, defects fixed)]
    gold[(g05_gold, L05<br/>dbt tables: star schema<br/>fct_order_items, fct_daily_demand<br/>dim_product, dim_date)]
  end

  subgraph hub[Docker Hub, public, L06]
    img_ingest[[louisec13012/g05-ingestion:34c1620<br/>Python 3.14, the three scripts<br/>amd64 and arm64]]
    img_dbt[[louisec13012/g05-dbt:34c1620<br/>Python 3.12, dbt 1.12.7, transform/<br/>amd64 and arm64]]
  end

  pg --> airbyte
  pg --> extract
  kafka --> consume
  airbyte -- "9 tables, minus pwd, card_no, cvv: bronze/airbyte/" --> bronze
  extract -- "orders: bronze/extract/orders_by_day/" --> bronze
  consume -- "valid events: bronze/clickstream/, rejected: bronze/_dlq/" --> bronze
  bronze -. "read in place" .-> ext
  ext -- "load the working set (L04)" --> wh
  ext -- "dbt (L05)" --> silver
  silver --> gold
  wh --> analysts
  gold --> analysts[Analysts<br/>reports]
  gold --> ml[ML team<br/>fct_daily_demand]
  subgraph iac[Terraform, L08]
    tf[infra/terraform/<br/>1 bucket, 4 datasets, adopted<br/>plan: No changes]
    tfstate[(State<br/>gs://data-engineering-i1-g05-tfstate<br/>versioned, made by hand once)]
  end

  subgraph orch[Airflow 3.3.2, L07, on the platform machine]
    dag[g05_daily, 06:00 UTC<br/>extract_orders, source_freshness, dbt_build<br/>2 retries, phone alert on final failure]
  end

  img_ingest -. "packages" .-> ingestion
  img_dbt -. "runs dbt build" .-> silver
  dag -. "runs the images" .-> hub
  dag -. "extract_orders" .-> extract
  dag -. "dbt build: the gate" .-> silver
  tf -. "declares" .-> gcs
  tf -. "declares" .-> bq
  tf --- tfstate
```

Who can read bronze: every viewer of the shared class project, not only
group 5 ([infra/iam.md](../infra/iam.md)). Layout decided in
[ADR-0002](adr/0002-bronze-layout.md), columns described in the
[data dictionary](data-dictionary.md), cost in [costs.md](costs.md).

Decided in [ADR-0001](adr/0001-target-architecture.md). Containers were added
in L06, orchestration in L07 and Terraform in L08.

## Layers

| Layer | What lands here | What it guarantees | Who reads it |
|---|---|---|---|
| Bronze | Every source as it arrived: database tables and clickstream events, as files in Cloud Storage | Nothing that arrived is lost or changed. Duplicates stay in. Passwords, card numbers and CVVs never arrive | Only the silver jobs. No person and no report |
| Silver | One cleaned model per source: typed columns, duplicates removed by a written rule, defects fixed once | One agreed version of each fact, with no secrets | Gold models, data engineers |
| Gold | Star schemas for named questions, starting with daily demand | Ready to use without further cleaning, at a declared and tested grain | Analysts, the ML team |

## Decisions

| ADR | Decision | Status |
|---|---|---|
| [0001](adr/0001-target-architecture.md) | Two-tier: Cloud Storage for bronze, BigQuery for silver and gold | accepted |
| [0002](adr/0002-bronze-layout.md) | Bronze as snappy Parquet, partitioned by day | accepted |
| [0003](adr/0003-ingestion-modes.md) | Database by id cursor and daily snapshots, clickstream by stream; CDC rejected for now | accepted |
| [0004](adr/0004-warehouse-pricing.md) | BigQuery on demand, capped at 50 MiB per query; no capacity commitment | proposed |
| [0005](adr/0005-materialisations.md) | Staging and intermediate models as views, marts as tables | proposed |
| [0006](adr/0006-image-tags.md) | Public images on Docker Hub, tagged with the commit SHA; rollback by digest, retention of the tag in use and the one before | proposed |
| [0007](adr/0007-idempotency.md) | Every re-run replaces, never adds: one file per day with a fixed name, dbt views and tables rebuilt whole | proposed |
| [0008](adr/0008-remote-state.md) | Terraform state in a versioned Cloud Storage bucket, shared by the four members with their own Google login | accepted |
| [0009](adr/0009-cost-attribution.md) | Spend attributed by labels (`group`, `layer`, `managed_by`) on every declared resource, set by Terraform; a project per team at ten teams | proposed |

## Change log

| Lesson | What changed |
|---|---|
| L01 | First version: target architecture, planned |
| L02 | Bronze built in the group bucket; external tables in `g05_bronze`; access and lifecycle noted |
| L03 | Three roads into bronze replace the hand landing: the Airbyte connector, `extract_orders.py` and `consume_clickstream.py` with its schema and dead letter queue. Failure modes in [ingestion-failure-modes.md](ingestion-failure-modes.md) |
| L04 | The working set (`orders`, `order_items`, `product`) loaded from the Airbyte road into native tables in `g05_warehouse`, partitioned by day; `mv_daily_demand`; a 50 MiB cap per query. Measured in [warehouse-tuning.md](warehouse-tuning.md), pricing in ADR-0004, runbook in [runbooks/slow-query.md](runbooks/slow-query.md) |
| L05 | Silver and gold built by dbt in `transform/`, from the Airbyte road: staging views in `g05_silver`, star schema in `g05_gold`, the twin orders of the history removed, a country per buyer from the default address, ratings aggregated per product. 51 tests, freshness thresholds, acceptance criteria in [acceptance-criteria.md](acceptance-criteria.md), lineage in [lineage.md](lineage.md), materialisations in ADR-0005 |
| L06 | Both jobs packaged as images, built from the repository root behind an allowlist `.dockerignore`: `ingestion/Dockerfile` (Python 3.14 and the platform machine's library versions) and `transform/Dockerfile` (Python 3.12, dbt 1.12.7), with pinned base images and dependencies, a non-root user and no secret. Built for Intel and Apple Silicon processors (`linux/amd64`, `linux/arm64`) and pushed to Docker Hub, public, tagged by commit; the dbt image deleted, pulled back and rerun with the same result and digest ([reproduce.md](reproduce.md)); tags, rollback and retention in ADR-0006; installation notes in the README |
| L07 | The pipeline on a schedule: Airflow 3.3.2 (`orchestration/`) runs one DAG, `g05_daily`, at 06:00 UTC: `extract_orders.py` in a new by-day mode (one file per day, overwritten on re-run, under `bronze/extract/orders_by_day/`), then `dbt source freshness`, then `dbt build` as the gate. Two retries five minutes apart, one phone alert after the last. Seen working: a scheduled run, a fire drill whose poison row never reached gold, a back-fill with its prediction written first (six days as predicted, the seventh missed and explained). The launchd extractor job retired. Idempotency in ADR-0007, write-up in [orchestration.md](orchestration.md), runbook in [runbooks/failed-run.md](runbooks/failed-run.md) |
| L08 | The bucket and the four datasets (`g05_bronze`, `g05_warehouse`, `g05_silver`, `g05_gold`) declared in `infra/terraform/` and adopted with import blocks, not recreated; `terraform plan` prints `No changes` for all five. State in `gs://data-engineering-i1-g05-tfstate`, versioned (ADR-0008). A drift made by hand, caught by `plan` and overwritten; `fmt` and `validate` checked on every pull request that touches `infra/`. What is declared, what is not and why, in [infra.md](infra.md) |
| L09 | Every declared resource labelled `group`, `layer`, `managed_by` through Terraform (applied 2026-11-24 21:35 UTC); the convention, what stays unattributable, the largest cost (BigQuery Analysis, dbt tests, spike of 2026-11-22), the ledger and the budget we asked for in [costs.md](costs.md); attribution in ADR-0009. `int_orders_without_twins` becomes a table, the one optimisation measured |
