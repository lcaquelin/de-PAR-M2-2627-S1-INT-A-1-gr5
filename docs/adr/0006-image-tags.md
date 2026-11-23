# ADR-0006: Public images on Docker Hub, tagged with the git commit they were built from

- **Status:** proposed
- **Date:** 2026-11-22
- **Author:** Louise Caquelin
- **Lesson:** L06

## Context

Each job of the platform now ships as an image, built from the repository root
with its own Dockerfile:

- `louisec13012/g05-ingestion`: the ingestion scripts (`ingestion/Dockerfile`);
- `louisec13012/g05-dbt`: the dbt project in `transform/` (`transform/Dockerfile`).

Two questions follow: where the images are stored, and what name each version
gets. The facts that matter:

- **Who must pull them.** The group members; the teacher; a member of another
  group, who must follow our installation notes on a machine with only Docker
  (L06 brief); later, the scheduler (lesson 7).
- **Our code is private.** Lesson 1 asks for a private GitHub repository,
  "so other groups cannot read your work", kept as it is until the marks are
  published.
- **No budget.** Every account we use is a free one.
- **No secret in any image.** `.dockerignore` lets in only the scripts, the
  schema, the dbt project and the pinned dependencies; the settings (`.env`)
  and the Google login are given at `docker run`.
- **Docker Hub, free account.** Unlimited public repositories, at most one
  private repository (Docker Hub usage and limits, docs.docker.com). The course
  asks each of us for a Docker Hub account before session 6; the images use
  Louise's, `louisec13012`.
- **Artifact Registry.** Private, with access managed by Google Cloud (IAM);
  free up to 0.5 GiB stored, then $0.10 per GiB per month (Artifact Registry
  pricing page). Whoever pulls needs a Google login with read access to the
  repository.
- **First image pushed:** `louisec13012/g05-dbt:a77856d`, on 22 Nov, digest
  `sha256:e01c6a4e8802d5704af02bbd0b7d7e3c1236536c26ac9cf1542eb75392a4d828`
  (tag deleted on 23 Nov under the retention policy below).
- **Two kinds of processors.** The group works on Windows PCs (Intel or AMD,
  `amd64`) and on Macs. An Apple Silicon Mac (`arm64`) could not pull the first
  images, built on a PC for `amd64` only (`docs/reproduce.md`, "Tested on
  another machine").

## Options considered

Where the images are stored:

| Option | For | Against |
|---|---|---|
| **Docker Hub, public** | Free; anyone pulls with no login, a member of another group included | Anyone can read the code inside; pulls without a login are rate-limited per IP address; the images live in one member's account |
| Docker Hub, private | The code stays hidden | One private repository on a free account, for two images; nobody else can pull without access to that account |
| Artifact Registry in `data-engineering-i1` | Private; access managed with the rest of the project; close to a future Cloud Run job | Every puller needs a Google login and read access, another group's member too; billed past 0.5 GiB; creating a repository needs a permission we have not checked |

What goes in a tag:

| Option | For | Against |
|---|---|---|
| **Git short SHA** (`a77856d`) | One tag, one commit: the code inside any image is found on GitHub in one click | Not readable by a person, and does not say which tag is newer (Docker Hub's Tags tab does) |
| Date (`2026-11-22`) | Readable and sorted | Two builds the same day collide, and a date does not say which code is inside |
| Semantic version (`1.2.0`) | Tells a consumer what kind of change came | Nobody consumes our images as a product; someone must choose a number at every release |
| `latest` | None | Moves at every push: a rerun can silently get other code. The brief forbids it |

## Criteria

- **Who must pull (decisive).** A member of another group must pull and run
  our images on a machine with only Docker. Public Docker Hub needs nothing
  from them; private Docker Hub cannot give them access on a free account;
  Artifact Registry needs a Google login and access granted to them.
- **Privacy.** Artifact Registry and private Docker Hub keep our code private;
  public Docker Hub shows it. No secret is at stake, only code.
- **Cost.** Public Docker Hub is free; Artifact Registry is free only up to
  0.5 GiB stored.
- **Traceability.** The tag must say which code is inside: only the commit SHA
  does.

Public Docker Hub wins on who must pull and on cost, and loses on privacy.
The commit SHA is the only tag that names the code.

## Decision

Both images are stored on Docker Hub, in **public** repositories under the
account `louisec13012`. Each image is tagged with the **short SHA of the commit
it was built from**, built from a clean working tree (`git status` shows
nothing to commit). `latest` is never used, and a tag is never pushed twice.
Each image is built for both processors at once (`linux/amd64` and
`linux/arm64`), so that one tag serves every machine.

## Consequences

- **Privacy, stated plainly.** The GitHub repository stays private, as lesson 1
  requires. The images are public on purpose: a machine with only Docker, and
  a member of another group, must be able to pull them, and a free Docker Hub
  account cannot share a private image with anyone. They hold no secret, but
  anyone can read our scripts, our dbt models, and the names of our GCP project
  and bucket in them.
- **Easier:** anyone runs a job with one `docker pull`; the code inside an
  image is found from its tag alone.
- **Harder:** every build needs a clean working tree, and each push adds a
  version to keep track of.
- **To watch:** pulls without a login are rate-limited per IP address, so a
  whole class behind one connection can hit the limit; `docker login` lifts it.
  The images depend on one member's personal account.

### Rollback: the exact commands

To go back to an earlier image, run it by its **digest**, recorded at every
push in `docs/reproduce.md` (Pushes). A tag could be pushed again; a digest
always points to the same image. The pushed tags are listed, newest first, in
the Tags tab of each repository on Docker Hub.

Today `34c1620` is the only tag of each image: the earlier ones held the same
image and were deleted (retention, below). It is the image to go back to once
a newer one is pushed. The dbt one, in PowerShell:

```powershell
# 1. Pull the earlier image by its digest.
docker pull louisec13012/g05-dbt@sha256:d9d663b7a6e7b77ebe09354a0fb7ff06d971db177017adec3cffc714170cf90c

# 2. Run it in place of the current one: same command as usual, older image.
docker run --rm -v "$env:APPDATA\gcloud\application_default_credentials.json:/secrets/adc.json:ro" -e GOOGLE_APPLICATION_CREDENTIALS=/secrets/adc.json louisec13012/g05-dbt@sha256:d9d663b7a6e7b77ebe09354a0fb7ff06d971db177017adec3cffc714170cf90c build
```

The digest of an image built for both processors serves both: on an Intel PC
or an Apple Silicon Mac, Docker picks the matching version.

Then fix forward: `git revert` the faulty commit on `main`, and build and push
the result. It gets a new commit, so a new tag; the old tag is never reused.

### Retention policy

On Docker Hub, for each image, these tags survive:

1. the tag in use, as long as it is in use;
2. the tag before it, the rollback target, until the next push replaces it;
3. the tags cited as evidence in `docs/reproduce.md`, until the marks are
   published.

A tag whose content is entirely in a newer tag (the same manifest for each
processor it holds) is deleted at once, whatever the rules above: going back to
it would run the same image, and the digests it was checked with stay readable
through the newer tag. This is how `a77856d` and `3f5507b` were deleted from
Docker Hub on 2026-11-23: their only version, `amd64`, is the one inside
`34c1620`.

Every other tag is deleted when a new one is pushed. Test builds get a local
tag (`g05-dbt:test`), are never pushed, and are removed with `docker rmi` once
the real tag is pushed. On each member's machine, only the images in use are
kept.

Why: a short list leaves no doubt about which tag to run, and every public tag
is a copy of our code that anyone can read; an old tag kept for nothing is an
old version of our code on display.

The deletions actually run, on the members' machines and on Docker Hub, are
recorded with their output in `docs/reproduce.md`.

### What would change our mind

- If the teacher, or a later rule, required our code to stay private outside
  GitHub too: Artifact Registry, with read access granted to whoever must pull.
- If the jobs moved to Google Cloud (a Cloud Run job, for instance): Artifact
  Registry in `europe-west1`, pulled from inside Google, with no Docker Hub
  limit, and access managed with the rest of the project.
- If pulls without a login kept hitting Docker Hub's limit: log in before
  pulling, or move to Artifact Registry.
- If another team consumed our images as a product: a semantic version tag
  next to the SHA, to tell them what kind of change came.
- If the images must not depend on one member's account: a Docker Hub
  organization (paid) or Artifact Registry.