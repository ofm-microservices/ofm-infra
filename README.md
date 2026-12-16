# OFM Infra

Local orchestration, image build/import, Helm deployment, dependencies and observability; no business logic.

## Ownership and flow

Compose dependencies; k3d/Kubernetes + Helm workloads; Kafka/Debezium, Prometheus/Grafana, Vector/ClickHouse, OTEL/Tempo.

## Technologies and libraries

Just, Docker Compose, k3d/K3s, Kubernetes, Helm, PostgreSQL, Kafka, Debezium, Redis, RustFS, Elasticsearch, Prometheus, Grafana, Loki, Tempo, ClickHouse. Tests: shell reconciliation tests; no Go suite.

## Configuration

| Variable | Purpose |
|---|---|
| `SONAR_TOKEN` | Optional token for SonarQube integration. |
| `SONARQUBE_URL` | SonarQube endpoint used by automation. |
| `SONARQUBE_BROWSER_URL` | Browser-accessible SonarQube URL. |
| `SONARQUBE_DOCKER_NETWORK` | Docker network used by SonarQube tooling. |

Deployment settings otherwise live in `justfile`, scripts, Compose files, and Helm values.


## Validation

Shell tests include `migration/debezium-server/reconcile-connectors.test.sh`. Validate deployment with the scripts, Compose, k3d and Helm; this repository has no Go test suite.

## Local system

```sh
just up
just down
just infra-logs
just infra-ps
```

`just up` builds/imports images, starts Compose dependencies, creates k3d and deploys Helm workloads. `just down` removes runtime infrastructure while preserving the host-mounted ClickHouse data directory. The default host path is `${OFM_K3D_CLICKHOUSE_DATA:-${XDG_DATA_HOME:-$HOME/.local/share}/ofm/k3d/clickhouse}`; retain that directory to keep experiment history across cluster recreation. Check the current `justfile`; older k3s recipes may be stale.

## Related references

- Shared contracts: [ofm-common](https://github.com/ofm-microservices/ofm-common)
