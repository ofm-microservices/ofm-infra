#!/usr/bin/env bash
set -euo pipefail

# Compose cannot remove containers created by an older project or manually
# because those containers have no current Compose ownership labels. Keep this
# list limited to containers declared by the local OFM infrastructure stack.
containers=(
    ofm-auth-service-postgres
    ofm-chat-service-postgres
    ofm-file-service-postgres
    ofm-file-service-rustfs
    ofm-gig-service-postgres
    ofm-gig-service-redis
    ofm-mail-service-redis
    ofm-migration-bridge
    ofm-migration-cdc-reconciler
    ofm-migration-debezium
    ofm-migration-health-exporter
    ofm-migration-kafka
    ofm-migration-kafka-topic-init
    ofm-migration-monolith-debezium
    ofm-migration-postgres-bridge
    ofm-migration-recovery-bridge
    ofm-migration-recovery-bridge-live
    ofm-migration-redis
    ofm-migration-schema-registry
    ofm-monolith-postgres
    ofm-order-saga-service-postgres
    ofm-order-service-postgres
    ofm-order-service-redis
    ofm-payment-service-postgres
    ofm-payment-service-redis
    ofm-realtime-service-redis
    ofm-registration-saga-service-postgres
    ofm-review-service-postgres
    ofm-review-service-redis
    ofm-search-service-elasticsearch
    ofm-user-service-postgres
    ofm-user-service-redis
)

docker rm -f "${containers[@]}" 2>/dev/null || true
