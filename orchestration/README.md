# Orchestration

Airflow 3.3.2 runs the pipeline every day at 06:00 UTC: one DAG,
`dags/g05_daily.py`, three tasks, each one of the lesson 6 images. What it
does and why each task is safe to re-run: `docs/orchestration.md`. When it
fails: `docs/runbooks/failed-run.md`.

| File | What it is |
|---|---|
| `docker-compose.yaml` | Airflow's own quick-start, 3.3.2, downloaded unchanged |
| `docker-compose.override.yaml` | What we change: our image, the Docker socket for the worker and scheduler, the settings from `.env`, 2 worker slots, no triggerer |
| `Dockerfile` | `apache/airflow:3.3.2`, pinned by digest, plus the Docker provider |
| `.env.example` | Copy to `.env` (never committed) and fill in |
| `dags/g05_daily.py` | The DAG |

## Start it

On the platform machine, with Docker Desktop and the company stack running
(the extractor joins its network, `albert-marketplace_default`), from this
folder:

```bash
cp .env.example .env               # then fill it in
docker build -t g05-airflow:3.3.2 .
docker compose pull --ignore-buildable
docker compose up airflow-init     # once: creates Airflow's database
docker compose up -d
```

UI: http://localhost:8080 (`airflow` / `airflow`). Check that the worker
reaches the host's Docker:

```bash
docker compose exec airflow-worker python -c "import docker; print(docker.from_env().version()['Version'])"
```

The ingestion image with the by-day mode is built on this machine until it is
on Docker Hub, from the repository root:

```bash
docker build -f ingestion/Dockerfile -t g05-ingestion:<commit> .
```

and its tag set in `dags/g05_daily.py`.

## Stop it

`docker compose stop`, from this folder. Everything is kept: `docker compose
start` brings it back, and the next run catches up the latest missed day.
