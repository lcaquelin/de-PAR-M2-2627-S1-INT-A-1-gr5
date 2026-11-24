# Access to the bronze bucket

Bucket: `gs://data-engineering-i1-g05`, project `data-engineering-i1`.
Read on 2026-11-05 with `gcloud storage buckets get-iam-policy` and the
Cloud Storage `testIamPermissions` API.

## Bindings on the bucket

| Principal | Role | Scope | Why |
|---|---|---|---|
| `projectOwner:data-engineering-i1` | `roles/storage.legacyBucketOwner` | bucket | Google's default when a bucket is created |
| `projectEditor:data-engineering-i1` | `roles/storage.legacyBucketOwner` | bucket | Google's default |
| `projectViewer:data-engineering-i1` | `roles/storage.legacyBucketReader` | bucket | Google's default |
| `projectOwner:data-engineering-i1` | `roles/storage.legacyObjectOwner` | bucket | Google's default |
| `projectEditor:data-engineering-i1` | `roles/storage.legacyObjectOwner` | bucket | Google's default |
| `projectViewer:data-engineering-i1` | `roles/storage.legacyObjectReader` | bucket | Google's default |

We have added no binding of our own.

## What this means in practice

The project is shared by the whole class, not by group 5 alone. A group
member's account (tested with Dhia Ben Cheikh's) is allowed, on this bucket:

- `storage.objects.get`, `storage.objects.list`: read all of bronze
- `storage.objects.create`, `storage.objects.delete`: write and delete files
- `storage.buckets.update`, `storage.buckets.delete`, `storage.buckets.setIamPolicy`:
  change, delete, or re-grant the bucket

These come from a project-level role we cannot read (`getIamPolicy` on the
project is refused). If other students hold the same role, which is likely,
any of them can read the customers' names, emails and addresses in bronze, and
delete the bucket.

## What we can and cannot change

- **Cannot:** narrow access below the project level. Bucket bindings only add
  access; there is no deny in the basic model, and the project policy is not
  ours.
- **Can:**
  - keep the secrets out entirely (`pwd`, `card_no`, `cvv` never land,
    ADR-0002);
  - give consumers no access to this bucket at all. Bronze holds unmasked
    personal data, and consumers read gold only (ADR-0001). The ML team's
    service account gets read access to the gold tables in BigQuery, in a
    later lesson;
  - grant this bucket only to the jobs that build silver, with the narrowest
    role they need;
  - rely on soft delete (7 days, on by default) to recover deleted objects.
- **To raise with the teaching team:** a project per group, or a group-scoped
  role, would let each group protect its own bronze.

---

# Access to the BigQuery Data Warehouse & Column Security

Project: `data-engineering-i1`  
Evaluated for Governance & Access Control.

## Data Catalog Taxonomies & Policy Tags

| Taxonomy | Policy Tag | Display Name | IAM Fine-Grained Reader (`roles/datacatalog.categoryFineGrainedReader`) | Purpose |
|---|---|---|---|---|
| `data_governance_taxonomy` | `pii_restricted` | PII Restricted | Lead Data Engineer / Compliance Admin | Restricts direct access to plain-text phone numbers, precise addresses, and raw IDs |
| `data_governance_taxonomy` | `confidential` | Confidential Financial | Financial Ops Service Account | Restricts payment metadata and sensitive transaction details |

## Warehouse Dataset Access Bindings

| Principal | Role | Dataset / Resource Scope | Why |
|---|---|---|---|
| `group-05-engineers` | `roles/bigquery.admin` | `dbt_staging`, `dbt_silver`, `dbt_gold` | Pipeline development, model maintenance, and dbt execution |
| `serviceAccount:dbt-runner@...` | `roles/bigquery.dataEditor`, `roles/bigquery.jobUser` | All Group 5 BigQuery Datasets | Automated transformation runner |
| `analysts@data-engineering-i1...` | `roles/bigquery.dataViewer` | `dbt_gold` | Read access to aggregated gold marts; denied column access to `pii_restricted` columns |
| `bi-reporting-sa@...` | `roles/bigquery.dataViewer` | `dbt_gold` (views only) | Read-only reporting access with masked or tokenized identifiers |

## Column-Level Access Enforcement

1. **Deny by Default:** When BigQuery columns are tagged with `pii_restricted`, users with generic `roles/bigquery.dataViewer` or `roles/bigquery.user` receive an access denied error (`Access Denied: Table ... User does not have permission to access policy tag ...`) if they attempt `SELECT phone, shipping_address`.
2. **Authorized Views & Marts:** Downstream BI dashboards and analysts query gold dimension and fact views where sensitive fields are either hashed (`SHA256`) or excluded entirely.