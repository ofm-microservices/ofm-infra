#!/usr/bin/env bash
set -euo pipefail

cluster="${OFM_K3D_CLUSTER:-ofm}"
namespace="${OFM_K3D_NAMESPACE:-ofm}"
kubeconfig="${OFM_K3D_KUBECONFIG:-$HOME/.kube/k3d-ofm.yaml}"

if ! k3d cluster list | awk 'NR > 1 {print $1}' | grep -qx "$cluster"; then
    echo "k3d cluster '$cluster' does not exist; create it with 'just k3d-build-up'" >&2
    exit 1
fi

k3d cluster start "$cluster"
mkdir -p "$(dirname "$kubeconfig")"
k3d kubeconfig get "$cluster" > "$kubeconfig"

kubectl_cmd=(kubectl --kubeconfig "$kubeconfig")
if [[ ! -r "$kubeconfig" ]]; then
    kubectl_cmd=(sudo kubectl --kubeconfig "$kubeconfig")
fi

"${kubectl_cmd[@]}" wait --for=condition=Ready nodes --all --timeout=180s
if "${kubectl_cmd[@]}" get namespace "$namespace" >/dev/null 2>&1; then
    if "${kubectl_cmd[@]}" -n "$namespace" get deployments -o name | grep -q .; then
        "${kubectl_cmd[@]}" -n "$namespace" wait --for=condition=Available deployment --all --timeout=300s

        # Kafka can restart independently of the k3d node containers. With the
        # current kafka-go readers, a service may rejoin the group as Stable but
        # retain an empty partition assignment after that broker restart. Restart
        # Kafka-consuming workloads only after Compose has reported Kafka and the
        # topic bootstrap healthy; this forces a fresh group assignment before any
        # new experiment begins. The runner and observability deployments stay up.
        kafka_consumers=(
            auth-service user-service registration-saga-service gig-service
            file-service chat-service payment-service order-service
            order-saga-service review-service search-service realtime-service
            mail-service monolith
        )
        for deployment in "${kafka_consumers[@]}"; do
            if "${kubectl_cmd[@]}" -n "$namespace" get deployment "$deployment" >/dev/null 2>&1; then
                "${kubectl_cmd[@]}" -n "$namespace" rollout restart "deployment/$deployment" >/dev/null
            fi
        done
        for deployment in "${kafka_consumers[@]}"; do
            if "${kubectl_cmd[@]}" -n "$namespace" get deployment "$deployment" >/dev/null 2>&1; then
                "${kubectl_cmd[@]}" -n "$namespace" rollout status "deployment/$deployment" --timeout=180s
            fi
        done
    else
        echo "namespace '$namespace' has no deployments yet; skipping rollout checks"
    fi
fi

echo "k3d cluster '$cluster' is running; existing locally loaded images and persistent volumes were preserved"
