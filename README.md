# OFM Infrastructure

## Purpose

ofm-infra owns local orchestration and observability for the OFM system. It builds and imports images, provisions Compose and k3d/Kubernetes dependencies, deploys Helm workloads, and supplies Grafana, Prometheus, Loki, Tempo, ClickHouse, Kafka, and Debezium configuration. It does not own service business logic. Status: active local infrastructure.

## Boundaries

- Compose provisions databases, brokers, caches, and object storage.
- Helm and Kubernetes manifests deploy application workloads.
- Scripts build and import deterministic local images.
- Observability configuration connects logs, metrics, traces, and experiment audit data.
- k8s/ contains deployment manifests that are not service code.

Service repositories own application behavior, migrations, and Docker build definitions. The experiment service is maintained in ../ofm-experiment-service.

## Local development

Run from this repository:

    just infra-all
    just k3s-up
    just k3s-down
    just infra-logs
    just infra-ps

Image/build settings, cluster names, namespace, database ports, broker endpoints, and observability URLs are configured by the Justfile, scripts, and local environment values. Read PORTS.md before changing a port. Never commit credentials or generated state.

ClickHouse data survives `just down` and k3d cluster recreation. The server node mounts the host directory `${OFM_K3D_CLICKHOUSE_DATA:-${XDG_DATA_HOME:-$HOME/.local/share}/ofm/k3d/clickhouse}` and the Helm chart binds its retained ClickHouse volume there. Keep that directory when cleaning local development state; it is outside the k3d cluster and is not removed by Compose teardown.

## Build and operations

scripts/k3s-build-images.sh builds service and experiment images; scripts/k3d-up.sh installs the Helm release and reconciles the experiment runner manifest. Helm values define runtime image tags; Kubernetes workloads must use images produced for the same local release.

Use Grafana, Prometheus, Loki, Tempo, ClickHouse, Kafka consumer groups, Debezium Connect, and database health checks together when diagnosing the system. This repository is local-development tooling, not a production deployment specification.

