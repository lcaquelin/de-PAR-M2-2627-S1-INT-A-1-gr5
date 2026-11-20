# ADR-0004: Pay BigQuery on demand, capped at 50 MiB per query; no capacity commitment

- **Status:** proposed
- **Date:** 2026-11-20
- **Authors:** Dhia Ben Cheikh, Saumya Joshi
- **Lesson:** L04

## Context

BigQuery charges compute in one of two ways: **on demand**, by the bytes each
query reads, or **capacity**, by the slots (units of compute) reserved, used or
not. The warehouse is now loaded (`docs/warehouse-tuning.md`) and we have to
choose.

**Prices, europe-west1 (Belgium), read on Google's BigQuery pricing page on
2026-11-20, in USD:**

| Model | Price | Notes from the page |
|---|---|---|
| On demand | $7.50 per TiB read; the first TiB each month free, per account | Up to 2,000 concurrent slots shared by the project's queries |
| Standard edition, pay as you go | $0.044 per slot-hour | No commitment; billed per second, with a one-minute minimum |
| Standard edition, 1-year commitment | $0.0396 per slot-hour | |
| Standard edition, 3-year commitment | $0.0352 per slot-hour | |
| Enterprise edition | $0.066 per slot-hour ($0.0594 1-year, $0.0528 3-year) | |

**Our workload, measured.** From BigQuery's own job history
(`INFORMATION_SCHEMA.JOBS_BY_PROJECT`, every successful query that read a
`g05_*` dataset from 2026-10-21 to 2026-11-20, job
`g05_l04_workload_30d_20261120_184017`):

| | 30 days |
|---|---|
| Queries | 168, by 2 people, on 3 days (busiest day: 135) |
| Bytes billed | 2,161,115,136 (0.0020 TiB) |
| Largest single query billed | 52,428,800 bytes |
| Slot time used | 3.79 slot-hours |

That is a team building the warehouse, not people using it: almost all of it is
the measurements of lesson 4.

**Our workload once in use, estimated.** The forecast reads daily demand once a
day (Q1, 1,179,992 bytes). Analysts and dashboards ask questions like Q2 and Q3.
Taking the largest of them, Q2 at 10,533,392 bytes, a hundred times a day,
every day: 100 × 10,533,392 × 30 = **0.029 TiB a month**. The traffic is
concentrated in office hours (the busiest hours in the job history are 12:00 to
13:00 and 16:00 Paris time), with long idle periods: nights, weekends, and every
day nobody works on the project.

## Options considered

| Option | For | Against |
|---|---|---|
| **On demand** | We pay only for what we read; our month fits in the free TiB with room to spare; nothing to reserve or size | The bill has no ceiling of its own: one careless query reads whole tables, and BigQuery runs it unless a cap stops it |
| Standard edition, pay as you go | No commitment; the bill depends on compute time, not on table size | Paid per slot-second used, so idle time is free, but each burst is billed for at least a minute; nothing in our workload needs it |
| Standard edition, 1- or 3-year commitment | Predictable monthly bill; cheaper per slot-hour | Paid every hour of the month, used or not, for a year or more; a fixed cost for a workload that is idle most of the time |
| Enterprise edition | More features | Costs 50% more per slot-hour than Standard, for features we do not use |

## Criteria

- **Cost at our volume.** On demand: 0.0020 TiB measured, 0.029 TiB estimated
  in use, both inside the free TiB: **$0 a month**. Even without the free TiB,
  the measured month would cost 0.0020 × $7.50 = **$0.015**. The same month on
  Standard pay as you go would cost at least 3.79 slot-hours × $0.044 =
  **$0.17**, before the one-minute minimum per burst.
- **Shape of the workload.** Bursts in office hours and long idle periods: what
  on demand is priced for, and what a commitment charges for anyway.
- **Risk.** On demand's risk is the careless query. It is handled by the cap
  (deliverable 7): 50 MiB per query by default, seen to refuse a 90 MiB
  `SELECT *` (`docs/warehouse-tuning.md`).

**The crossover.** On demand costs $7.50 × (T − 1) for T TiB a month above the
free TiB. A commitment of S slots costs S × price × 730 hours a month, whatever
we read. They are equal when:

> T = 1 + (S × price × 730) / 7.50

| Commitment | Monthly cost | On demand costs the same at |
|---|---|---|
| 50 slots, Standard, 1 year ($0.0396) | 50 × 0.0396 × 730 = $1,445.40 | 1 + 1,445.40 / 7.50 = **193.7 TiB a month** |
| 50 slots, Standard, 3 years ($0.0352) | $1,284.80 | **172.3 TiB a month** |
| 100 slots, Standard, 1 year | $2,890.80 | **386.4 TiB a month** |

The page does not give the smallest reservation that can be bought; 50 and 100
slots are illustrations, and each slot added moves the crossover by
730 × 0.0396 / 7.50 = 3.85 TiB a month (1-year). Against our estimated
0.029 TiB, the cheapest line above is **nearly 6,000 times** our volume
(172.3 / 0.029).

## Decision

**On demand, with `maximum_bytes_billed` at 50 MiB as the default for every
`bq` query** (`warehouse/bigqueryrc`), and no reservation or commitment.

## Consequences

- **Easier:** nothing to size, reserve or renew; the warehouse costs nothing
  while idle; every query's cost is its bytes, which the tuning work reduces.
- **Harder:** the bill is unbounded by design. The cap protects only the queries
  run where it is set: a query in the console without the setting, or from a
  script that does not pass it, is not capped. One query cannot cost more than
  the cap, but many small ones can add up; a budget alert (lesson 9) is the other
  half.
- **What we give up:** a predictable bill, and guaranteed compute. On demand
  shares up to 2,000 slots with the project's other queries, and the project is
  shared by the whole class.
- **What would change our mind, as numbers to watch** (the job-history query
  above, run monthly):
  - **Bytes billed by `g05` queries above 1 TiB in a month:** the first month
    that costs anything. Re-check the arithmetic; nothing to switch yet.
  - **Above 150 TiB in a month for three months running:** within reach of the
    cheapest commitment's 172 to 194 TiB. Price a Standard reservation then.
  - **A deadline that slots shared with the class cannot meet** (a dashboard or
    a forecast run that must finish in time, and does not): the reason to
    reserve would then be guaranteed capacity, not price.
