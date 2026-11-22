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

Status at L05: **bronze is built and fed by three roads**: a connector, a
hand-written extractor and a stream consumer. **The working set is loaded into
native BigQuery tables** (`g05_warehouse`), partitioned by day, with a
materialised view for daily demand and a cap on every query
([warehouse-tuning.md](warehouse-tuning.md)). **Silver and gold are built by
dbt** (`transform/`): views in `g05_silver`, one row per key with each defect
fixed in one place (the twin orders of the history included), and a star
schema of tables in `g05_gold`, checked by 51 tests on every build ([acceptance-criteria.md](acceptance-criteria.md),
[lineage.md](lineage.md)). Every other box is planned and names the lesson that
builds it. The L02 hand landing (`land_export.py`) was a
one-off: its files stay in `bronze/<table>/`.

```mermaid
flowchart LR
  subgraph sources[Source systems: company stack]
    pg[(PostgreSQL<br/>marketplace)]
    kafka[[Kafka<br/>clickstream]]
  end

  subgraph ingestion[Ingestion, L03, on one platform machine: Dhia's Mac]
    airbyte[Airbyte connector, every 24 h<br/>7 tables: incremental, id cursor<br/>customer, product: full daily snapshot]
    extract[extract_orders.py<br/>cursor on order_id<br/>daily at 06:00, launchd]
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

  pg --> airbyte
  pg --> extract
  kafka --> consume
  airbyte -- "9 tables, minus pwd, card_no, cvv: bronze/airbyte/" --> bronze
  extract -- "orders: bronze/extract/" --> bronze
  consume -- "valid events: bronze/clickstream/, rejected: bronze/_dlq/" --> bronze
  bronze -. "read in place" .-> ext
  ext -- "load the working set (L04)" --> wh
  ext -- "dbt (L05)" --> silver
  silver --> gold
  wh --> analysts
  gold --> analysts[Analysts<br/>reports]
  gold --> ml[ML team<br/>fct_daily_demand]
```

Who can read bronze: every viewer of the shared class project, not only
group 5 ([infra/iam.md](../infra/iam.md)). Layout decided in
[ADR-0002](adr/0002-bronze-layout.md), columns described in the
[data dictionary](data-dictionary.md), cost in [costs.md](costs.md).

Decided in [ADR-0001](adr/0001-target-architecture.md). Orchestration (L07),
containers (L06) and Terraform (L08) are added to this diagram as they are
built.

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

## Change log

| Lesson | What changed |
|---|---|
| L01 | First version: target architecture, planned |
| L02 | Bronze built in the group bucket; external tables in `g05_bronze`; access and lifecycle noted |
| L03 | Three roads into bronze replace the hand landing: the Airbyte connector, `extract_orders.py` and `consume_clickstream.py` with its schema and dead letter queue. Failure modes in [ingestion-failure-modes.md](ingestion-failure-modes.md) |
| L04 | The working set (`orders`, `order_items`, `product`) loaded from the Airbyte road into native tables in `g05_warehouse`, partitioned by day; `mv_daily_demand`; a 50 MiB cap per query. Measured in [warehouse-tuning.md](warehouse-tuning.md), pricing in ADR-0004, runbook in [runbooks/slow-query.md](runbooks/slow-query.md) |
| L05 | Silver and gold built by dbt in `transform/`, from the Airbyte road: staging views in `g05_silver`, star schema in `g05_gold`, the twin orders of the history removed, a country per buyer from the default address, ratings aggregated per product. 51 tests, freshness thresholds, acceptance criteria in [acceptance-criteria.md](acceptance-criteria.md), lineage in [lineage.md](lineage.md), materialisations in ADR-0005 |
