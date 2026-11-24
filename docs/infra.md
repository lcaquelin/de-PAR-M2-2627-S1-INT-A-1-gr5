# Infrastructure as code

The bucket and the four datasets that lessons 2 to 5 created outside
Terraform are declared in `infra/terraform/` and adopted with import blocks,
not recreated. What is not declared, and why, is listed below. On 2026-11-23,
`terraform plan` printed, for the five declared resources:

```text
No changes. Your infrastructure matches the configuration.
```

The state lives in `gs://data-engineering-i1-g05-tfstate`, versioned
([ADR-0008](adr/0008-remote-state.md)). Every pull request that touches
`infra/` runs `terraform fmt -check`, `terraform init -backend=false` and
`terraform validate` (`.github/workflows/terraform.yml`); that job needs no
cloud access. `plan` and `apply` run on the members' machines, with their own
Google login.

## How to run it

From `infra/terraform/`, with Terraform 1.9 or later (1.17.2 used) and a
`gcloud auth application-default login`:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars   # macOS: cp
terraform init
terraform plan
```

- **Before an apply,** tell the group: the state is shared. Apply a saved
  plan, so that what runs is what was read. Terraform refuses it if the state
  changed in between:

  ```powershell
  terraform plan -out="$env:TEMP\change.tfplan"
  terraform apply "$env:TEMP\change.tfplan"
  ```

- **If `init` cannot reach `registry.terraform.io`** (connections reset, seen
  on 2026-11-23 on a home network), download the provider in a browser from
  `https://releases.hashicorp.com/terraform-provider-google/8.10.0/terraform-provider-google_8.10.0_windows_amd64.zip`,
  then install it from disk. Terraform still checks the zip against the hashes
  in `.terraform.lock.hcl`:

  ```powershell
  New-Item -ItemType Directory -Force -Path "$env:LOCALAPPDATA\terraform-plugins\registry.terraform.io\hashicorp\google"
  Move-Item "$env:USERPROFILE\Downloads\terraform-provider-google_8.10.0_windows_amd64.zip" "$env:LOCALAPPDATA\terraform-plugins\registry.terraform.io\hashicorp\google\"
  terraform init -plugin-dir="$env:LOCALAPPDATA\terraform-plugins"
  ```

## Resources

| Resource | Why it exists | Made by hand? |
|---|---|---|
| `google_storage_bucket.bronze` (`data-engineering-i1-g05`) | The landing zone from lesson 2: the three roads write bronze under `bronze/`. Lifecycle rules move its objects to Nearline at 30 days, Coldline at 90 and Archive at 365 (the rule kept in `infra/lifecycle.json` since lesson 2); deleted objects are kept 7 days | no — adopted |
| `google_bigquery_dataset.bronze` (`g05_bronze`) | External tables over the files in `bronze/`, so bronze can be queried where it lies; dbt reads them as its sources | no — adopted |
| `google_bigquery_dataset.warehouse` (`g05_warehouse`) | The working set of lesson 4, loaded into native tables partitioned by day, with `mv_daily_demand` | no — adopted |
| `google_bigquery_dataset.silver` (`g05_silver`) | The staging and intermediate views dbt builds: one row per key, defects fixed (lesson 5) | no — adopted |
| `google_bigquery_dataset.gold` (`g05_gold`) | The star schema dbt builds, the only layer consumers read (lesson 5, ADR-0001) | no — adopted |
| State bucket (`data-engineering-i1-g05-tfstate`) | Holds Terraform's state, versioned, shared by the four members; cannot manage itself | yes, once (2026-11-06) |

## What is not declared, and why

- **The service account from lesson 2.** It does not exist: students cannot
  create service accounts in the class project
  ([ingestion-failure-modes.md](ingestion-failure-modes.md)). The connector
  writes to the bucket with an HMAC key on Dhia's user account, and Terraform's
  `google_storage_hmac_key` only creates keys for service accounts.
- **Access.** No `google_storage_bucket_iam_member` or
  `google_bigquery_dataset_iam_member`. The jobs run under the members' own
  accounts, which already reach the bucket and the datasets through a
  project-level role we can neither read nor change
  ([infra/iam.md](../infra/iam.md)); a binding would add nothing. The bucket's
  bindings and the datasets' access lists are Google's defaults plus each
  dataset's creator as owner. They are not declared, so Terraform neither
  manages them nor reports a change to them.
- **Tables and views.** Terraform declares the datasets only. dbt builds silver
  and gold (`transform/`); the external tables of `g05_bronze` and the tables
  of `g05_warehouse` come from lesson 2, by hand, and from `warehouse/*.sql`.
- **Labels on what Terraform does not declare.** Since lesson 9 every declared
  resource carries the convention: `group` and `managed_by` from the provider's
  `default_labels`, `layer` on each resource ([docs/costs.md](costs.md)). The
  state bucket, the tables inside the datasets and the BigQuery jobs carry
  none of it: a dataset's labels do not pass to its tables, nor to the
  queries that read them.
- **An absent description.** The drift test below showed that Terraform cannot
  remove a description. `g05_silver` and `g05_gold` have none in the code: a
  description added to them by hand would show in `plan`, but an `apply` would
  not remove it.

## How the platform was adopted

| When (UTC) | What | Plan |
|---|---|---|
| 2026-11-06 | The bucket and `g05_bronze` imported, the dataset under the address `google_bigquery_dataset.silver` | (not kept) |
| 2026-11-23 | The address renamed `bronze` in the code. Without a `moved` block, `plan` proposed to import `bronze` and destroy `silver`: two addresses for the same dataset, `g05_bronze` | `Plan: 1 to import, 0 to add, 1 to change, 1 to destroy.` |
| 2026-11-23 18:12 | `moved` block applied: the state now calls `g05_bronze` `google_bigquery_dataset.bronze` | `Apply complete! Resources: 0 added, 1 changed, 0 destroyed.` |
| 2026-11-23 18:16 | `g05_warehouse`, `g05_silver` and `g05_gold` imported as they were | `Apply complete! Resources: 3 imported, 0 added, 0 changed, 0 destroyed.` |

After the imports:

```text
google_bigquery_dataset.bronze: Refreshing state... [id=projects/data-engineering-i1/datasets/g05_bronze]
google_bigquery_dataset.silver: Refreshing state... [id=projects/data-engineering-i1/datasets/g05_silver]
google_bigquery_dataset.gold: Refreshing state... [id=projects/data-engineering-i1/datasets/g05_gold]
google_storage_bucket.bronze: Refreshing state... [id=data-engineering-i1-g05]
google_bigquery_dataset.warehouse: Refreshing state... [id=projects/data-engineering-i1/datasets/g05_warehouse]

No changes. Your infrastructure matches the configuration.
```

The `moved` block was then removed: Terraform refuses a move from
`google_bigquery_dataset.silver` while a resource of that name is declared, and
`g05_silver` needed that name.

## A drift caused and caught

**The change.** On 2026-11-23 at 18:23 UTC, Louise set a description on
`g05_warehouse` with `bq`, outside Terraform. The code declared none:

```powershell
bq update --description "Changed outside Terraform for the L08 drift test" data-engineering-i1:g05_warehouse
```

**The plan that caught it:**

```text
  # google_bigquery_dataset.warehouse will be updated in-place
  ~ resource "google_bigquery_dataset" "warehouse" {
      - description                     = "Changed outside Terraform for the L08 drift test" -> null
        id                              = "projects/data-engineering-i1/datasets/g05_warehouse"
        # (21 unchanged attributes hidden)

        # (4 unchanged blocks hidden)
    }

Plan: 0 to add, 1 to change, 0 to destroy.
```

**The decision: overwrite.** The change was a test that nobody wanted to keep,
and since lesson 8 the code is the reference: a change goes through a pull
request, not through the console or `bq`. Adopting it would have written a test
sentence into the code.

**Overwriting took two attempts.** The first `apply` reported
`Resources: 0 added, 1 changed, 0 destroyed.`, but the next `plan` showed the
same difference, and `bq show` still had the description:

```text
  "description": "Changed outside Terraform for the L08 drift test",
```

What we observed: Terraform can write a description, but not remove one;
taking it out of the code leaves BigQuery's in place. The code now declares one
for `g05_warehouse` (`infra/terraform/main.tf`), and the second `apply`
replaced the test text:

```text
  ~ resource "google_bigquery_dataset" "warehouse" {
      ~ description                     = "Changed outside Terraform for the L08 drift test" -> "Lesson 4 warehouse: native tables, partitioned by day. Managed by Terraform in infra/terraform."
```

Then `plan` printed `No changes. Your infrastructure matches the configuration.`,
and `bq show` had the declared description. The lesson: an `apply` that reports
success is a claim. The proof is the next `plan`, and the resource itself.

**In an emergency, the answer would be the opposite: adopt.** If the change had
been a fix made by hand during an incident, an `apply` would undo the fix.
Whoever made it tells the group at once that nobody applies; the same day, a
pull request copies the change into the code, and its `plan` must print
`No changes` before it is merged. Only then can anyone apply again.
