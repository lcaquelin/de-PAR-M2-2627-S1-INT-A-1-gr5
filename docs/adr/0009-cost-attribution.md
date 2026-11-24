# ADR-0009: Attribute spend by labels on every declared resource, set by Terraform

- **Status:** proposed
- **Date:** 2026-11-24
- **Author:** Louise Caquelin
- **Lesson:** L09

## Context

Every group of the class works in one Google Cloud project,
`data-engineering-i1`, on one billing account that we cannot read. A billing
line carries five dimensions: what (the SKU), where (project, region), when,
how much, and who. Google fills in the first four; **who** is blank unless
labels say it, and a line without a label can never be attributed afterwards.

What we own, on 2026-11-24: one bucket and four BigQuery datasets declared in
Terraform since lesson 8, one state bucket made by hand, the tables and views
dbt builds, and the queries we run. Our largest cost is BigQuery Analysis
(8.82 GiB billed since 2026-10-01, 69 % of it dbt tests), and it is billed to
the query job, not to the dataset it reads ([costs.md](../costs.md)). Four
people work on the platform; there is one environment.

## Options considered

| Option | Buys us | Costs us |
|---|---|---|
| **Labels on every resource** (chosen) | One project, one bill, attribution by a query on the labels; set in one block of Terraform and one `apply` | Labels apply forward only; nothing enforces them on what Terraform does not declare (tables, jobs, the state bucket) |
| A project per team | Attribution for free, from the project line, and a hard boundary between groups | A project to provision per group, which only the teaching team can do; reading another group's data becomes awkward |
| Tags instead of labels | Inherited by children, and can be required by an IAM policy | Organisation-level setup we do not have; tags come back in lesson 10 |
| Split the bill by hand | Nothing to set up | Somebody's afternoon every month, and always wrong: the bill has no line per group |

## Criteria

- **What we can do with our rights.** We can update the labels of our own
  bucket and datasets; we cannot create a project, a tag key or a budget.
  Only labels pass.
- **Cost of keeping it right.** Set in the provider's `default_labels`, two of
  the three keys reach any resource added later without anyone remembering.
  Splitting by hand has to be redone every month.
- **Coverage of the largest cost.** No option on resources attributes our
  queries; a project per team would, since jobs are billed to the project that
  runs them.

## Decision

Every resource declared in `infra/terraform/` carries `group`, `layer` and
`managed_by` (the convention in [costs.md](../costs.md)), set by Terraform and
never in the console. Spend is attributed by grouping the bill on `group`.

## Consequences

- **Easier:** from 2026-11-24 21:35 UTC, our bucket and datasets are
  separable from the other groups' in the bill, by a query.
- **What it does not do:** nothing before that moment is attributed, and never
  will be. Nothing enforces the convention: a table, a job or a bucket made by
  hand carries no label, and nobody is told. Our largest line, queries, stays
  unattributed until the jobs carry labels themselves.
- **To watch:** a resource in the bill with `group` missing, which means
  something was made outside Terraform.
- **With ten teams on the platform, we would not add labels.** We would give
  each team **its own project** under a shared folder: the project line
  attributes every cost, queries included, with no convention to keep, and the
  billing export can be read per project. Shared data would live in one
  project the others read from, and the labels would then describe what is
  inside a team's project (`layer`), not whose it is. Where an organisation
  exists, **tags required by policy** would replace the convention we cannot
  enforce today, and dbt would set **job labels** on every query it runs.
