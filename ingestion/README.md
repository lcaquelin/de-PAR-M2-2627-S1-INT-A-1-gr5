# Ingestion

Arrives in **L03 · Batch, streaming, CDC**: the pipelines that bring Albert's
Marketplace's data into the bronze layer.

In **L06** the three scripts are packaged as one image, built by the
`Dockerfile` in this folder. `requirements.txt` names the libraries the scripts
need, at the versions of the platform machine; `constraints.txt` fixes the
version of every library in the image. How to run the image: the root
`README.md`, "Run the jobs with Docker".
