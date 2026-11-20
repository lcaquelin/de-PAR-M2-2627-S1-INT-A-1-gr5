# ADR 0004: Warehouse Edition & Pricing Model Selection

## Status
Accepted

## Context
Albert's Marketplace needs an analytical data warehouse built on Google BigQuery in region `europe-west1`. We evaluated two primary pricing models available in BigQuery Editions:

1. **BigQuery Standard Edition (Capacity-based)**:
   - Cost: $0.044 per slot-hour (minimum 100 slots commitment when running).
   - Flat monthly minimum (100 slots baseline 24/7):
     $$\text{100 slots} \times \$0.044/\text{hour} \times 730\text{ hours/month} = \mathbf{\$3,212.00/\text{month}}$$
   - Autoscale down to 0 slots with baseline slot reservations:
     Even if baseline is capped at 16 slots with auto-scaling to absorb spikes during scheduled pipeline hours (assuming active ~10 hours per day):
     $$16 \text{ slots} \times \$0.044 \times 10 \text{ hours/day} \times 30 \text{ days} \approx \mathbf{\$211.20/\text{month}}$$

2. **BigQuery On-Demand (Per-Query Analysis)**:
   - Cost: **$7.50 per TiB** of data processed ($6.822 \times 10^{-12}$ per byte) in `europe-west1`.
   - Free Tier: **1 TiB per month** of query data processing is included at $0 cost per billing account.

### Workload Characteristics
- Albert's Marketplace is an early-to-mid stage e-commerce platform.
- Total warehouse footprint across all 4 native tables (`orders`, `order_items`, `customer`, `product`) is **~35 MB**.
- Batch ingestion jobs run once daily; ad-hoc analytics and metric reporting occur intermittently during business hours.
- Expected monthly query volume is **under 20 GB** of data scanned.

## Decision
We select the **BigQuery On-Demand** pricing model.

### Crossover Analysis
To evaluate when Standard Edition becomes more cost-effective:
- Assuming the lowest feasible committed slot footprint of Standard Edition costs approximately **$211.20/month**.
- At the on-demand rate of $7.50 / TiB:
  $$\frac{\$211.20}{\$7.50/\text{TiB}} \approx \mathbf{28.16\text{ TiB/month}}$$
- Even if a minimal 4-slot commitment reservation could be achieved (~$29.20/month):
  $$\frac{\$29.20 - \$0.00}{\$7.50/\text{TiB}} \approx \mathbf{3.89\text{ TiB/month}}$$
  Accounting for the 1 TiB free tier, a project must scan over **4.89 TiB/month** before capacity-based Standard Edition becomes cheaper.

At our warehouse footprint (~35 MB per full scan across all tables), an analyst would need to execute over **140,000 full unpruned table scans per month** to reach 4.89 TiB. Our expected analytical workload scans less than 20 GB per month, resulting in **$0.00 billed compute cost** under the free tier.

## Consequences
- **Positive**:
  - Compute cost is $0.00 during normal monthly operations.
  - Burst capability up to 2,000 slots without paying idle capacity fees.
- **Negative / Risks**:
  - Risk of runaway queries (e.g., Cartesian joins) consuming quota.
- **Mitigation Guardrails**:
  - Enforce `maximum_bytes_billed = 104857600` (100 MB) on all ad-hoc and dashboard sessions.
  - Require partition and cluster pruning on all large queries.

## Revision Triggers
This decision must be formally re-evaluated if:
1. Monthly query volume sustainably exceeds **3.5 TiB/month**.
2. Query concurrency requires dedicated slot queuing for strict SLA guarantees.