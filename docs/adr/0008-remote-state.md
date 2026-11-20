# 0008. Store Terraform state remotely in GCS

## Status
Accepted

## Context
Terraform requires a state file to map real-world cloud resources to local configuration. Storing state locally on a single developer's laptop risks state corruption, concurrent modification conflicts, and lacks visibility for team members[cite: 8, 14].

## Decision
We store the Terraform state remotely in a dedicated Google Cloud Storage bucket (`gs://data-engineering-i1-g05-tfstate`) under the `platform` prefix, with object versioning enabled.

## Consequences
- **Read Access:** Restricted to authorized project members via Google Cloud IAM permissions on the state bucket[cite: 8].
- **State Deletion Impact:** If the state file is deleted, Terraform loses its mapping to existing cloud resources and treats them as orphaned[cite: 8, 14]. Because object versioning is enabled, previous state revisions can be restored from history to recover[cite: 8].
