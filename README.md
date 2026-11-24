# Albert's Marketplace data platform: group repo

This repository is your group's data platform for **Albert's Marketplace**, the
fictional European beauty marketplace of the Data Engineering & Cloud
Infrastructure course (MSA-DAT09-02, Albert School).

It starts almost empty. Every lesson adds a layer on top of the previous one. By
the end of the course it holds the platform your group defends orally:
- ingestion
- a bronze, silver and gold warehouse
- containerised jobs and orchestration
- infrastructure as code
- cost controls and a security baseline

## Team

Group 5. Each member adds their own row, in their own commit.

| Name | GitHub | Role |
|---|---|---|
| Dhia Ben Cheikh | [@dhiabencheikh](https://github.com/dhiabencheikh) | |
| Louise CAQUELIN | [@lcaquelin](https://github.com/lcaquelin) | |
| Saumya Joshi    | [@sjoshi-rgb](https://github.com/sjoshi-rgb) | |
| | | |

## How this repo grows

| Lesson | What your group adds | Where |
|---|---|---|
| L01 · Architecture decision frame | Data-flow matrix, first ADR, architecture diagram v1, star schema sketch | `docs/` |
| L02 · Object storage foundations | Bronze layer on Cloud Storage, data dictionary v1 | `docs/` |
| L03 · Batch, streaming, CDC | Ingestion pipelines | `ingestion/` |
| L04 · SQL warehouses | Warehouse tables, three costed queries | `docs/` |
| L05 · dbt and the medallion pattern | Silver and gold models, tests | `transform/` |
| L06 · Packaging data jobs | Dockerfiles for the ingestion job and dbt | `ingestion/`, `transform/` |
| L07 · Airflow | A scheduled DAG | `orchestration/` |
| L08 · Terraform | The platform as code, `terraform plan` in CI | `infra/`, `.github/workflows/` |
| L09 · FinOps | Labels, a budget alert, one measured optimisation | `infra/`, `docs/` |
| L10 · Security and governance | Least-privilege access, PII redaction, data classification | `infra/`, `transform/`, `docs/` |

Starter files for later lessons arrive as **pull requests** opened by the
teaching team. Review and merge them like any other change.

## How we work

- **Every change goes through a pull request,** reviewed by another member
  before it reaches `main`.
- **One decision, one ADR** in `docs/adr/`. Every member writes at least one. At
  the oral defence, each of you defends a technical choice unprepared.
- **The commit history is graded.** Commit in small steps, with messages that
  say why.
- **Never commit secrets:** no `.env` files, no service-account keys.
  `.gitignore` blocks the usual names; it cannot catch everything.
- **Keep `docs/architecture.md` current.** It is the diagram you present at the
  defence.

## Layout

```
docs/
  architecture.md    target architecture and medallion layers
  data-flows.md      data-flow matrix
  adr/               architecture decision records
  model/             dimensional model sketches
ingestion/           from L03
transform/           from L05
orchestration/       from L07
infra/               from L08
```

## Run the jobs with Docker (L06)

Every job ships as an image on Docker Hub, public (ADR-0006). A new teammate
needs nothing but Docker Desktop: no Python, no dbt, no library. The commands
are the same in PowerShell (Windows) and in the Terminal (macOS), except the
login path in step 3 and the first line of step 5.

| Image | What it runs | Python |
|---|---|---|
| `louisec13012/g05-ingestion:34c1620` | `extract_orders.py`, `consume_clickstream.py`, `land_export.py` | 3.14.6; the platform machine runs 3.14.8, the same 3.14 line |
| `louisec13012/g05-dbt:34c1620` | the dbt project in `transform/` | 3.12: `dbt-bigquery` 1.12.4 declares Python up to 3.13 |

Each image holds two versions, one for Intel and AMD processors
(`linux/amd64`) and one for Apple Silicon Macs (`linux/arm64`): Docker picks
the one that fits the machine. Each tag is the short SHA of the commit the
image was built from. These are the images in use; every push, with its
digest, is listed in `docs/reproduce.md` (Pushes).

### 1. Pull the images

```powershell
docker pull louisec13012/g05-ingestion:34c1620
docker pull louisec13012/g05-dbt:34c1620
```

### 2. Check them, with no login

```powershell
docker run --rm louisec13012/g05-ingestion:34c1620
docker run --rm louisec13012/g05-ingestion:34c1620 land_export.py --help
docker run --rm louisec13012/g05-dbt:34c1620
docker run --rm louisec13012/g05-dbt:34c1620 ls --resource-type model
```

You should see `Python 3.14.6`; the usage of `land_export.py`; dbt Core
`1.12.7` with the `bigquery` plugin `1.12.4`; and the 14 dbt models, from
`marketplace.marts.dim_date` to `marketplace.staging.stg_shipping_details`.

### 3. Lend the jobs your Google login

The jobs that use Google Cloud log in as you: no key and no secret is in any
image. They need the login file that `gcloud auth application-default login`
creates once on your machine, lent read-only at each run. Check the connection
to BigQuery (it reads no table and changes nothing):

Windows (PowerShell):

```powershell
docker run --rm -v "$env:APPDATA\gcloud\application_default_credentials.json:/secrets/adc.json:ro" -e GOOGLE_APPLICATION_CREDENTIALS=/secrets/adc.json louisec13012/g05-dbt:34c1620 debug --connection
```

macOS (Terminal):

```bash
docker run --rm -v "$HOME/.config/gcloud/application_default_credentials.json:/secrets/adc.json:ro" -e GOOGLE_APPLICATION_CREDENTIALS=/secrets/adc.json louisec13012/g05-dbt:34c1620 debug --connection
```

You should see `Connection test: [OK connection ok]` and `All checks passed!`.
The warning `No project ID could be determined` is harmless: the project is set
in `transform/profiles.yml`.

### 4. Run the jobs

- **dbt:** the same command as step 3, with `build` instead of
  `debug --connection`. Group members only: it rewrites `g05_silver` and
  `g05_gold`.
- **Ingestion:** `extract_orders.py` and `consume_clickstream.py` write to the
  shared bucket, so they run on the platform machine only (lesson 3), never
  from a laptop. `land_export.py` reads the legacy CSV export, which holds
  passwords and card numbers (ADR-0001), so it stays on the platform machine
  too.

**Tested** on 2026-11-22. Steps 1 and 2 by Carla Chaume, outside group 5, on
a Mac with Apple Silicon, from these instructions alone. Her first attempt
stopped at step 1: the images were then built for Intel and AMD processors
only. After the rebuild for both processors, every command worked as written
(transcripts in `docs/reproduce.md`, "Tested on another machine"). Steps 2
and 3, and the pull of the dbt image, by Louise Caquelin on Windows.

### 5. Build and push a new version (maintainers)

From the repository root, on a clean working tree, so that the image matches a
commit. Both processors are built at once; this needs Docker Desktop's
containerd image store (Settings, General, "Use containerd for pulling and
storing images"). In the macOS Terminal, the first line is
`tag=$(git rev-parse --short HEAD)`.

```powershell
git status
$tag = git rev-parse --short HEAD
docker build --platform linux/amd64,linux/arm64 -f ingestion/Dockerfile -t "louisec13012/g05-ingestion:$tag" .
docker build --platform linux/amd64,linux/arm64 -f transform/Dockerfile -t "louisec13012/g05-dbt:$tag" .
docker push "louisec13012/g05-ingestion:$tag"
docker push "louisec13012/g05-dbt:$tag"
docker buildx imagetools inspect "louisec13012/g05-dbt:$tag"
```

`git status` must show nothing to commit. The last command must list
`linux/amd64` and `linux/arm64`. Then add the push to `docs/reproduce.md`
(Pushes), update the tags in this section, and apply the retention policy of
ADR-0006. A library upgrade changes `requirements.txt` and `constraints.txt`
together: the header of `constraints.txt` says how.

## Data

The source system is Albert's Marketplace's company repo (link on the course
site). Its data is synthetic or derived from public datasets; its licence and
attribution are stated there.

## Ownership

**No licence is granted for this repository.**
- **The template:** this README, the `docs/` templates and the folder structure
  remain the course author's intellectual property. Do not reuse them outside
  the course.
- **Your work:** what your group writes here belongs to your group.
