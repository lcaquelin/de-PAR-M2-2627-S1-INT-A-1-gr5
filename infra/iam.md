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
