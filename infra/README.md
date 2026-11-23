# Infrastructure

The group's cloud resources, declared as code since **L08 · Terraform**.

| Path | What it holds |
|---|---|
| `terraform/` | The bucket and the four datasets, adopted with import blocks; the state is in `gs://data-engineering-i1-g05-tfstate` ([ADR-0008](../docs/adr/0008-remote-state.md)) |
| `iam.md` | Who can reach the bronze bucket, and what we can and cannot change |
| `lifecycle.json` | The lifecycle rule written in L02, before Terraform. `terraform/main.tf` now holds the same rule and is the reference: a change goes there, not here |

- **From L08,** changes go through code and a pull request, not through the
  console. How to run Terraform, why each resource exists, and what is not
  declared: [docs/infra.md](../docs/infra.md).
- **On every pull request** that touches `infra/`, the CI runs
  `terraform fmt -check` and `terraform validate`. `plan` and `apply` run on
  the members' machines.
- **L09** adds labels and budgets; **L10** tightens access.
