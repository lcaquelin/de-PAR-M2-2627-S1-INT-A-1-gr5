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

Status at L02: **bronze is built**. Every other box is planned and names the
lesson that builds it.

```mermaid
flowchart LR
  subgraph sources[Source systems: company stack]
    pg[(PostgreSQL<br/>marketplace)]
    kafka[[Kafka<br/>clickstream]]
  end

  subgraph gcs[Cloud Storage, europe-west1]
    bronze[(Bronze, built L02<br/>gs://data-engineering-i1-g05/bronze<br/>Parquet, snappy, dt= by day<br/>Standard, cooling to Archive)]
  end

  subgraph bq[BigQuery, europe-west1]
    ext[g05_bronze<br/>external tables, L02]
    silver[(Silver<br/>dbt staging<br/>L05)]
    gold[(Gold<br/>star schemas<br/>L05)]
  end

  csv[/Legacy CSV export/] -- "land_export.py, minus pwd, card_no, cvv (L02)" --> bronze
  pg -- "batch / CDC, minus pwd, card_no, cvv (L03)" --> bronze
  kafka -- "stream consumer (L03)" --> bronze
  bronze -. "read in place" .-> ext
  bronze -- "load (L04)" --> silver
  silver --> gold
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

## Change log

| Lesson | What changed |
|---|---|
| L01 | First version: target architecture, planned |
| L02 | Bronze built in the group bucket; external tables in `g05_bronze`; access and lifecycle noted |
