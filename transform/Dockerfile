# Image of the dbt runner: the dbt project in transform/, with dbt and its
# BigQuery adapter. Built from the repository root, so that .dockerignore applies:
#     docker build -f transform/Dockerfile -t <name>:<tag> .

# Same pinned base image as the ingestion image.
FROM python:3.12.12-slim-bookworm

# No .pyc files written in the image, logs printed at once, and no usage
# statistics sent by dbt to dbt Labs.
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    DBT_SEND_ANONYMOUS_USAGE_STATS=false

# dbt runs as a plain user, not as root. The user is created first because the
# project folder must belong to it: dbt writes target/, logs/ and dbt_packages/
# inside the project.
RUN useradd --create-home --uid 10001 app

WORKDIR /app

# dbt and its adapter first, in a layer of their own: when only a model
# changes, the next build reuses this layer instead of reinstalling dbt.
COPY transform/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# The dbt project, owned by the plain user.
COPY --chown=app:app transform/ transform/
USER app
WORKDIR /app/transform

# dbt packages installed now, at build time, at the versions in
# package-lock.yml (dbt_utils 1.4.1): every run of this image uses exactly the
# same packages, and needs no download to start.
RUN dbt deps

# profiles.yml is in the project folder. It holds no secret (method: oauth):
# the Google login is given at "docker run", never copied here.
ENV DBT_PROFILES_DIR=/app/transform

# The dbt command is chosen at "docker run", for example
#     docker run --rm <name>:<tag> build
# Without a command, the image only prints the dbt and adapter versions.
ENTRYPOINT ["dbt"]
CMD ["--version"]