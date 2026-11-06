# ADR 0004: Warehouse Pricing Model (On-Demand vs. Capacity)

## Status
Accepted

## Context
BigQuery offers two primary pricing models: On-Demand ($6.25/TB with 1 TB/month free) and Capacity-Based (slot reservations). We need to select the pricing model for our Brazilian E-Commerce data warehouse.

## Decision
We choose **On-Demand Pricing** for this project.

### Rationale:
1. **Data Volume**: The dataset is small (<1 GB). Even with repeated analytical queries, monthly usage stays well within the 1 TB free tier.
2. **Workload**: Analytical queries run periodically during developer tests and batch pipelines, not 24/7.
3. **Partitioning**: Partitioning and clustering keep query scan sizes small, making per-query costs negligible.
4. **No Idle Cost**: Capacity-based models incur fixed hourly slot charges even when no queries run.

## Consequences
- Total BigQuery compute cost remains $0.00 under the free tier.
- No slot reservation management required.
- We rely on partition filters and cost quotas to prevent accidental full-table scans.