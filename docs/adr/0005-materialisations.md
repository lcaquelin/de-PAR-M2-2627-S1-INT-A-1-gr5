# ADR 0005: Materialisation Strategy for Staging and Marts

- **Status:** Accepted
- **Date:** 2026-11-20
- **Authors:** Group 5

---

## Context
Our data platform transforms raw bronze tables into cleaned staging models and analytical marts (dimensions and facts). We must balance two competing operational pressures:
1. **Storage Cost:** Storing duplicate copies of raw and intermediate data in BigQuery increases our storage footprint.
2. **Query Performance & Compute Cost:** Analytical queries and BI dashboards re-reading raw or unindexed data recalculate joins and filters on every run, increasing compute scan fees.

We need an explicit materialisation strategy for each layer of our dbt transformation pipeline.

---

## Decision
We adopt a **"Views for Staging, Tables for Marts"** architecture:

1. **Staging layer (`transform/models/staging/`):** Materialised as **`view`** (`+materialized: view` in bronze).
2. **Marts layer (`transform/models/marts/`):** Materialised as **`table`** (`+materialized: table` in silver).

---

## Options Considered

| Option | Pros (Buys Us) | Cons (Costs Us) | Why Chosen / Rejected |
| :--- | :--- | :--- | :--- |
| **1. Everything as Views** | Zero duplicate storage cost; staging and marts are always 100% fresh in real-time. | Every BI query and analytical scan pays the full cost of re-executing joins, deduplication, and window functions across millions of rows. | **Rejected:** High analytical read latency and runaway query compute costs. |
| **2. Everything as Tables** | Blazing fast query reads across all intermediate and gold models. | Stale data between runs; doubles our storage footprint by duplicating raw bronze tables into physical staging tables. | **Rejected:** Wasteful storage spend on intermediate layers that end consumers never query directly. |
| **3. Views, then Tables (Ours)** | **Fresh staging logic with zero storage footprint; pre-computed, fast, cheap reads for analytical marts.** | Requires a periodic rebuild step (`dbt build`), and marts are only as fresh as the last scheduled pipeline execution. | **Accepted:** Best balance between compute cost, storage efficiency, and BI performance. |
| **4. Incremental Marts** | Drastically lower compute scan costs for massive, high-volume datasets by only processing new/modified rows. | Adds pipeline complexity: requires reliable update timestamps, merge keys, and intricate logic to handle late-arriving dimensions/reviews. | **Deferred:** At our current data scale (~200k rows), full table replacement takes seconds and carries zero risk of partition drift or duplicate rows. |

---

## Consequences & Trigger for Change

### What this layout makes cheap:
- Staging model definitions can be changed or refactored instantly with zero write/storage cost.
- Fact and dimension queries (`fct_order_items`, `fct_daily_demand`) perform zero runtime joins across raw sources, minimizing bytes scanned per query.

### What this layout makes awkward:
- Marts reflect a snapshot as of the last `dbt run`; intraday queries do not see sub-hourly source changes.

### What would force us to change (Trigger):
If our order volume scales past **10 million rows** and the full table refresh of `fct_order_items` exceeds **15 minutes** or becomes cost-prohibitive in daily rebuild compute, we will transition our fact models to **incremental materialisations** (`incremental_strategy = 'merge'`).