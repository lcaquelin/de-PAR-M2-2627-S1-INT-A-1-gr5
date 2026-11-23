# ADR-0008: Keep Terraform's state in a versioned Cloud Storage bucket

- **Status:** accepted
- **Date:** 2026-11-06, completed 2026-11-23
- **Authors:** Santiago Pastrana; options, criteria and consequences completed
  by Louise Caquelin
- **Lesson:** L08

This ADR first reached `main` without a review. Pull request #7 completes
it: the options, the criteria, and the answers to who can read the bucket and
what losing the state would cost. The decision itself is unchanged.

## Context

Terraform keeps a state file that maps each resource in the code to the real
one. `plan` compares three things: the code, the state and the cloud. Without
the state, Terraform does not know it manages anything.

The facts that matter:

- **Who runs Terraform.** Four members, on Windows and macOS, each with their
  own Google login. None of us can create a service account in the class
  project ([ingestion-failure-modes.md](../ingestion-failure-modes.md)). The
  CI only runs `fmt` and `validate` and holds no key, so `plan` and `apply`
  stay on our machines.
- **What the state holds.** Every attribute of the five resources
  (`infra/terraform/`), 20.7 KB on 2026-11-23. That includes the datasets'
  access lists, so members' email addresses. It holds no secret, because
  nothing we declare has one.
- **The project.** It is shared by the whole class, not by group 5 alone
  ([infra/iam.md](../../infra/iam.md)).

## Options considered

| Option | Buys you | Costs you |
|---|---|---|
| Local state, a `terraform.tfstate` file on one laptop | Nothing to set up | Only that laptop can plan or apply; the only copy is one disk failure from lost; it sits in the repository folder, kept out of git by `.gitignore` alone |
| A Cloud Storage bucket, through the `gcs` backend (chosen) | Every member reads and writes the same state with their own Google login; a lock object stops two runs at once; object versioning keeps every past state | A bucket made by hand that Terraform cannot manage, since its state would live inside it; anyone with a role on the shared project can read it |
| Terraform Cloud | Locking, run history and policies, run for us | An account per member and a token to keep; our state, with members' email addresses, on a third party's platform; one more tool for five resources |

## Criteria

- **Shared without a key.** Four people must run `plan` on the same state.
  The bucket uses the login each member already has; local state cannot be
  shared; Terraform Cloud needs an account and a token each.
- **Recovery.** If the state is deleted or damaged, we must get it back. The
  bucket keeps every version and soft-deletes for 7 days; local state keeps
  nothing; Terraform Cloud keeps a history.
- **Where the data stays.** The state names our resources and our email
  addresses. The bucket keeps it in the project, in `europe-west1`, with the
  rest of the platform.

The bucket meets all three.

## Decision

The state is stored in `gs://data-engineering-i1-g05-tfstate`, under the
prefix `platform` (`infra/terraform/versions.tf`), with object versioning on.
The bucket was made by hand once, on 2026-11-06: `europe-west1`, uniform
bucket-level access, 7-day soft delete.

## Consequences

### Who can read the bucket

Read on 2026-11-23 with `gcloud storage buckets get-iam-policy`. It has
Google's default bindings only, the same as the bronze bucket:

| Principal | Roles | Can |
|---|---|---|
| `projectViewer:data-engineering-i1` | `legacyBucketReader`, `legacyObjectReader` | Read the state |
| `projectEditor:data-engineering-i1`, `projectOwner:data-engineering-i1` | `legacyBucketOwner`, `legacyObjectOwner` | Read, overwrite and delete the state and the bucket |

The project is shared by the class, so every student with a role on it can
read our state, and every editor can delete it. That is acceptable today
because the state holds no secret. If we ever declared a key (an HMAC key, a
service account key), its secret would be written in the state in clear text.
It would then need a bucket that only the group can read, which the shared
project does not let us build.

### What happens if the state file is deleted

Terraform no longer knows that it manages anything. The resources themselves
are untouched.

- **The next `plan`.** `infra/terraform/imports.tf` still holds the five
  import blocks, so `plan` would propose to import the five resources again,
  and one `apply` would rebuild the state. Without those blocks, it would
  propose to create all five, and the `apply` would fail with "already
  exists" errors: nothing destroyed, but nothing managed either, and no drift
  caught any more.
- **Getting it back.** Versioning keeps every past state. On 2026-11-23 the
  bucket held 7 versions of `platform/default.tfstate`, one per write. Deleting
  the file only makes its last version noncurrent. It is restored by copying
  that version back; for example, the state of 2026-11-23 at 18:28 UTC:

  ```powershell
  gcloud storage ls --all-versions --long gs://data-engineering-i1-g05-tfstate/platform/
  gcloud storage cp "gs://data-engineering-i1-g05-tfstate/platform/default.tfstate#1795458499411475" gs://data-engineering-i1-g05-tfstate/platform/default.tfstate
  ```

- **If a version itself is deleted,** soft delete keeps it for 7 days.

### What else to watch

- **The lock.** Each run writes `platform/default.tflock` and deletes it at
  the end. A run that crashes leaves it behind, and the next run refuses to
  start: `terraform force-unlock` with the lock ID that Terraform prints
  removes it.
- **Old versions add up.** With versioning, every lock and every state write
  stays as a noncurrent version: 31 objects, 97 KiB on 2026-11-23. That costs
  next to nothing. A lifecycle rule could delete noncurrent versions after a
  while, as long as it keeps enough history to restore from.
- **The bucket is outside Terraform.** A change to it is recorded here, not in
  `infra/terraform/`.
