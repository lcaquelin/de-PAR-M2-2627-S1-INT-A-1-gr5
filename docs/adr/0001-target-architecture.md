# ADR-0001: Build a two-tier platform: raw files in Cloud Storage, modelled layers in BigQuery

- **Status:** proposed
- **Date:** 2026-10-29
- **Author:** Dhia Ben Cheikh
- **Lesson:** L01

## Context

Today Albert's Marketplace has one PostgreSQL database that serves the shop and
the analysts at once, plus a nightly CSV export of every table
([data flows](../data-flows.md), flows 7 and 8). It is none of the four
architectures: an operational database used for analytics, with no history, no
integration and a model built to record orders, not to add them up.

The facts that matter, from the v1.0.0 export, profiled on 2026-10-29:

- **Volume is small.** 27 tables, 206.3 MB as CSV. 222,644 orders over 1,096
  days: 203.1 a day on average, 402 at most.
- **The order history contains duplicates.** 2025 revenue is €12,986,430.85 as
  exported, duplicates included. The true figure depends on a rule for removing
  them that nobody has written down, and that rule is likely to change as we
  learn more about the data. It is decided in lesson 5.
- **The data is mixed.** Structured tables (orders, lines, payments), free text
  (review titles and bodies), image URLs, and a JSON clickstream on Kafka
  (`schema_version` 1).
- **Secrets sit beside analytical data.** `customer.pwd`, `payment_details.card_no`
  and `payment_details.cvv` are in the tables analysts query and in the nightly
  CSV.
- **The new consumer needs one table a day.** The ML team wants units sold per
  product, per country, per day, clean and tested, every day. Nobody needs
  seconds-fresh data.
- **The team** is four students who write SQL and Python, with no operations
  team. The course gives us one Google Cloud project.

## Options considered

| Option | For | Against |
|---|---|---|
| Warehouse only (BigQuery) | One system, SQL everywhere, managed | A raw copy could be kept as tables inside BigQuery, but then: it is readable only through BigQuery, not as open files any tool can read; the JSON clickstream must be forced into a table before it is stored; and the originals sit in the same system where cleaning happens, so one mistake there can damage them |
| Lake only (Cloud Storage files) | Cheapest storage; keeps everything raw, any format | No transactions, tests or access control for analysts; the revenue disagreement would just move from spreadsheets to files: a data swamp |
| **Two-tier: lake for bronze, warehouse for silver and gold** | Raw data kept unchanged and replayable; SQL and dbt for the modelled layers; each tier does what it is good at | Data stored twice (files and tables), and two systems to keep in step |
| Lakehouse (open table format, e.g. Iceberg via BigLake) | One copy of the data, warehouse guarantees on files | A management layer to learn and operate, for 206 MB of data; more moving parts than the team can defend |

## Criteria

| Criterion | What we need | Warehouse | Lake | Two-tier | Lakehouse |
|---|---|---|---|---|---|
| Workload | Reports and a daily ML table | Good | Poor | Good | Good |
| Data types | Tables, text, JSON events | Fair | Good | Good | Good |
| Freshness | Daily is enough | Good | Good | Good | Good |
| Team and skills | SQL and Python, no ops team | Good | Fair | Good | Poor |
| Cost | 206 MB; small at this volume, measured in L02 (`docs/costs.md`) | Good | Good | Good (a second copy, small at 206 MB) | Fair (time is the cost) |
| Governance | Keep secrets out, find PII, keep an audit trail | Fair | Poor | Good | Good |

Each rejected option fell on a different criterion:

- **Lake only, on workload and governance.** Analysts and the ML team need
  tested SQL tables with access control. Files alone give neither, so the
  revenue disagreement would simply move from spreadsheets to files.
- **Warehouse only, on governance.** We need the raw data kept exactly as it
  arrived (bronze), so every cleaning rule can be replayed. The duplicate rule
  above is exactly the kind that gets changed. Keeping those originals as open
  files, apart from the warehouse, is what warehouse-only does not give us.
- **Lakehouse, on team and skills.** It would give the same guarantees, but
  only by operating a table format ourselves: four students with no operations
  team, for 206 MB of data.

Freshness did not separate the options, because daily batches are enough.

## Decision

A two-tier platform in `europe-west1`:

- **Bronze:** the raw data as files in Cloud Storage, unchanged.
- **Silver and gold:** built in BigQuery with SQL (ELT, transformed by dbt).

Passwords, card numbers and CVVs are removed at extraction (lesson 3), so they
never reach bronze.

## Consequences

- **Easier:** replaying a corrected rule from bronze; querying with plain SQL;
  giving the ML team one tested gold table; keeping costs small at this volume
  (to be measured in L02).
- **Harder:** every table exists twice, as files and as tables. A change in a
  source column has to be followed through both tiers.
- **To watch:**
  - Bronze must stay raw: a cleaning step there destroys the evidence.
  - Consumers must never read bronze directly.
- **What would change our mind:**
  - Data growing until the second copy becomes a significant line in
    `docs/costs.md`.
  - Several engines needing to write the same tables.

  Either of these points to a lakehouse, with an open table format on the
  bucket. A consumer needing data fresher than a day would change how we load
  and process (ADR-0003, lesson 3), not necessarily this architecture: data
  can also be streamed into BigQuery.
