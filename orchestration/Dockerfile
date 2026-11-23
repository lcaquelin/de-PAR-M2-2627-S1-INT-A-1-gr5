# Airflow's own image plus the Docker provider, which is where DockerOperator
# comes from. Without it the DAG fails to import and the UI shows no DAG.
# Pinned at both ends, as in L06: the base by version and digest, the provider
# by version.
FROM apache/airflow:3.3.2@sha256:e9982ad3f49a60418622e1baf80c34b0daf3fa5091a336cb5ee61f0cdd189371
RUN pip install --no-cache-dir apache-airflow-providers-docker==4.5.9
