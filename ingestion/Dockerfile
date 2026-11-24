# Image of the ingestion jobs: extract_orders.py, consume_clickstream.py and
# land_export.py. Built from the repository root, so that .dockerignore applies:
#     docker build -f ingestion/Dockerfile -t <name>:<tag> .

# Base image pinned to an exact Python and Debian release, never python:3.14,
# which changes every time a new Python patch comes out. Python 3.14, the line
# the platform machine runs for the scheduled jobs: 3.14.8 there, 3.14.6 here;
# patch releases of one line bring bug and security fixes only. The digest pins
# it further: Docker republishes official images under the same tag when
# Debian gets fixes, and the digest is the one the images in use were built
# from.
FROM python:3.14.6-slim-bookworm@sha256:4c92ffcde4dd6f1ff72a24518f49fd4990b27134987dfa31a733badde66df9f8

# No .pyc files written in the image, and logs printed at once, not buffered.
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

# Dependencies first, in a layer of their own: when only a script changes, the
# next build reuses this layer instead of reinstalling every library.
# requirements.txt names the libraries the scripts need, at the versions of the
# platform machine; constraints.txt fixes the version of every library in the
# image, the dependencies of the dependencies included.
COPY ingestion/requirements.txt ingestion/constraints.txt ./
RUN pip install --no-cache-dir -r requirements.txt -c constraints.txt

# The scripts, and the schema the consumer checks every event against.
COPY ingestion/*.py ingestion/clickstream.schema.json ./

# The jobs run as a plain user, not as root.
RUN useradd --create-home --uid 10001 app
USER app

# No secret in the image: the settings (.env) and the Google login are given
# at "docker run", never copied here.
#
# No job runs by default, because the extractor and the consumer write to the
# shared bucket: the job is always named on purpose, for example
#     docker run --rm <name>:<tag> land_export.py /data/legacy_csv /data/out
# Without a job name, the image only prints its Python version.
ENTRYPOINT ["python"]
CMD ["--version"]