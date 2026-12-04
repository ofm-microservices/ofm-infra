#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
image_tag="${OFM_K3S_IMAGE_TAG:-$(bash "$repo_root/ofm-infra/scripts/k3d-image-tag.sh")}"
cluster="${OFM_K3D_CLUSTER:-${OFM_K3S_CLUSTER:-ofm}}"

resolve_host_ip() {
    local resolved="${OFM_K3D_EXTERNAL_HOST:-}"
    if [[ -n "$resolved" ]]; then
        printf '%s\n' "$resolved"
        return 0
    fi

    resolved="$(docker network inspect "k3d-$cluster" --format '{{(index .IPAM.Config 0).Gateway}}' 2>/dev/null || true)"
    if [[ -n "$resolved" ]]; then
        printf '%s\n' "$resolved"
        return 0
    fi

    resolved="$(ip route get 1.1.1.1 2>/dev/null | awk '{for (i=1; i<=NF; i++) if ($i == "src") {print $(i+1); exit}}' || true)"
    if [[ -n "$resolved" ]]; then
        printf '%s\n' "$resolved"
        return 0
    fi

    printf '%s\n' "172.19.0.1"
}

if ! command -v k3d >/dev/null 2>&1; then
    echo "k3d is not installed" >&2
    exit 1
fi

if ! k3d cluster list | awk 'NR>1 {print $1}' | grep -qx "$cluster"; then
    host_ip="$(resolve_host_ip)"
    k3d cluster create "$cluster" \
        --agents 1 \
        --servers 1 \
        --host-alias "${host_ip}:host.k3d.internal"
fi

images=(
    "ofm/monolith:${image_tag}"
    "ofm/api-gateway:${image_tag}"
    "ofm/auth-service:${image_tag}"
    "ofm/user-service:${image_tag}"
    "ofm/registration-saga-service:${image_tag}"
    "ofm/gig-service:${image_tag}"
    "ofm/file-service:${image_tag}"
    "ofm/chat-service:${image_tag}"
    "ofm/payment-service:${image_tag}"
    "ofm/order-service:${image_tag}"
    "ofm/order-saga-service:${image_tag}"
    "ofm/review-service:${image_tag}"
    "ofm/search-service:${image_tag}"
    "ofm/realtime-service:${image_tag}"
    "ofm/mail-service:${image_tag}"
    "ofm/migration-bridge:${image_tag}"
    "ofm/load-test-service:${image_tag}"
    "ofm/k6-full-system:${image_tag}"
)

for image in "${images[@]}"; do
    if ! docker image inspect "$image" >/dev/null 2>&1; then
        echo "missing local docker image: $image" >&2
        exit 1
    fi
done

echo "== import ${#images[@]} tagged OFM images into k3d cluster $cluster =="
k3d image import -c "$cluster" "${images[@]}"
