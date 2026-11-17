# ADR 0004: BigQuery Warehouse Editions vs On-Demand Pricing

- **Status**: Accepted
- **Date**: 2026-03-24
- **Author**: Group 05 Data Engineering Team
- **Deciders**: Albert's Marketplace Data Engineering Team

## Context
Albert's Marketplace needs an analytical warehouse engine in Google Cloud Platform (GCP) located in the `europe-west1` (Belgium) region. As data ingestion transitions from raw Cloud Storage Parquet files (Bronze layer) to native BigQuery tables (Silver layer), we must establish a cost-effective pricing model for our query workload.

Our data warehouse currently holds:
- ~408,560 `order_items` rows (~18.2 MB compressed storage).
- ~152,434 `orders` rows (~4.8 MB compressed storage).
- ~100,000 `customer` rows (~5.8 MB compressed storage).
- Dimension tables (`product`, `store`) accounting for < 10 MB.

Total active warehouse storage is well under 100 MB. Analytical queries and scheduled dbt batch transformations run intermittently rather than continuously.

## Decision
We choose the **BigQuery On-Demand Compute Pricing model** ($7.50 per TiB scanned in `europe-west1`) over **BigQuery Standard Edition** slot reservations ($0.044 per slot-hour, equivalent to ~$32.12/month per baseline of 100 slots).

## Considered Options
1. **On-Demand Compute**: Pay-per-query model based strictly on bytes scanned ($7.50 per TiB). Includes 1 TiB of free query processing per project per month.
2. **BigQuery Standard Edition**: Baseline capacity reservation priced at $0.044/slot-hour ($32.12/month for minimum 100 slots).

## Crossover Math Analysis
- **Standard Edition Base Monthly Cost**:
  $$100 \text{ slots} \times \$0.044/\text{slot-hour} \times 730 \text{ hours/month} = \$3,212.00 \text{ (Autoscaling max cap)}$$
  Even at a bare-minimum scaled-down active reservation of 1 baseline slot (or equivalent $32.12/month tier):
- **Crossover Volume**:
  $$\text{Break-even TiB} = \frac{\$29.20}{\$7.50/\text{TiB}} \approx 3.89 \text{ TiB/month}$$

At our current warehouse footprint (~40 MB per full table scan across all tables), an analyst would need to execute over **100,000 unpartitioned full table scans per month** to reach 3.89 TiB. Our expected analytical workload scans less than 50 GB per month, resulting in **$0.00 billed** (falling completely within the GCP 1 TiB free monthly tier).

## Consequences
- **Positive**:
  - Near-zero compute cost during development and batch ELT cycles.
  - Access to up to 2,000 bursting slots on-demand without paying idle capacity fees.
- **Negative / Risks**:
  - Risk of unbounded queries causing unexpected costs if an analyst runs an unpruned Cartesian product.
- **Mitigation Guardrails**:
  - Enforce `maximum_bytes_billed` = 1,073,741,824 bytes (1 GiB) limit per job on all automated pipelines and client sessions.
  - Use partition pruning and clustering to keep scans under 5 MB per analytical query.

## Revision Triggers
This decision must be formally re-evaluated if:
1. Monthly query volume sustainably exceeds **3.5 TiB/month**.
2. Workloads require workload management (reservation slot pools with priority queues between BI dashboards and batch dbt runs).
3. BigQuery introduces mandatory editions pricing deprecating the on-demand tier for project-level billing.