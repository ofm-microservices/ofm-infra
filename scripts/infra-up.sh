#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
infra_dir="$(cd "${script_dir}/.." && pwd)"
compose=(
    docker compose
    -f "${infra_dir}/docker-compose.migration.yaml"
    -f "${infra_dir}/docker-compose.migration-compact.yaml"
)

# Start only the broker and supporting infra before Kubernetes apps. The
# monolith CDC connector needs outbox tables created by those apps, so it is
# deliberately deployed after `k3d-up.sh` in the top-level `just up` recipe.
"${compose[@]}" up -d --build kafka migration-redis migration-schema-registry

topic_status="$(docker inspect -f '{{.State.Status}}:{{.State.ExitCode}}' ofm-migration-kafka-topic-init 2>/dev/null || true)"
if [[ "${topic_status}" != "exited:0" ]]; then
    "${compose[@]}" up -d kafka-topic-init
    "${compose[@]}" wait kafka-topic-init
    topic_exit_code="$(docker inspect -f '{{.State.ExitCode}}' ofm-migration-kafka-topic-init)"
    if [[ "${topic_exit_code}" != "0" ]]; then
        echo "Kafka topic initialization failed with exit code ${topic_exit_code}" >&2
        exit 1
    fi
fi

echo "Kafka and migration support infrastructure are ready."
