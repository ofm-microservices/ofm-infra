#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
image_tag="${OFM_K3S_IMAGE_TAG:-$(bash "$repo_root/ofm-infra/scripts/k3d-image-tag.sh")}"
cluster="${OFM_K3D_CLUSTER:-${OFM_K3S_CLUSTER:-ofm}}"
cluster_subnet="${OFM_K3D_SUBNET:-172.22.0.0/16}"
clickhouse_data="${OFM_K3D_CLICKHOUSE_DATA:-${XDG_DATA_HOME:-$HOME/.local/share}/ofm/k3d/clickhouse}"
clickhouse_node_path="/var/lib/ofm/clickhouse-persistent"
mkdir -p "$clickhouse_data"
if [[ "$(stat -c '%a' "$clickhouse_data")" != "777" ]]; then
    chmod 0777 "$clickhouse_data"
fi
clickhouse_data="$(cd "$clickhouse_data" && pwd -P)"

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
        --subnet "$cluster_subnet" \
        --port "80:80@loadbalancer" \
        --host-alias "${host_ip}:host.k3d.internal" \
        --volume "${clickhouse_data}:${clickhouse_node_path}@server:0"
else
    network_subnet="$(docker network inspect "k3d-$cluster" --format '{{(index .IPAM.Config 0).Subnet}}')"
    if [[ "$network_subnet" != "$cluster_subnet" ]]; then
        echo "k3d network k3d-$cluster uses $network_subnet; expected $cluster_subnet (set OFM_K3D_SUBNET to override)" >&2
        exit 1
    fi
    # A stopped cluster still owns the Docker network required by Compose,
    # but image import needs its server and agent nodes running.
    k3d cluster start "$cluster"
fi

server_node="k3d-${cluster}-server-0"
mounted_clickhouse_data="$(docker inspect "$server_node" --format "{{range .Mounts}}{{if eq .Destination \"$clickhouse_node_path\"}}{{.Source}}{{end}}{{end}}")"
if [[ "$mounted_clickhouse_data" != "$clickhouse_data" ]]; then
    echo "k3d server '$server_node' does not mount ClickHouse data at $clickhouse_node_path; run 'just down' then 'just up' to recreate it with persistent storage" >&2
    exit 1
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
k3d image import -c "$cluster" --mode direct "${images[@]}"

# Jobs and deployments may land on either the server or an agent. A successful
# import command is not sufficient unless every schedulable node has every
# requested tag in its containerd image store.
nodes=()
while IFS= read -r node; do
    case "$node" in
        "k3d-${cluster}-server-"*|"k3d-${cluster}-agent-"*) nodes+=("$node") ;;
    esac
done < <(docker ps --format '{{.Names}}')
if [[ ${#nodes[@]} -eq 0 ]]; then
    echo "no running k3d server or agent nodes found for cluster $cluster" >&2
    exit 1
fi

for node in "${nodes[@]}"; do
    for image in "${images[@]}"; do
        image_name="${image%:*}"
        image_version="${image##*:}"
        if ! docker exec "$node" crictl images 2>/dev/null | awk -v name="$image_name" -v tag="$image_version" '$1 == ("docker.io/" name) && $2 == tag { found=1 } END { exit !found }'; then
            echo "image $image is missing from k3d node $node" >&2
            exit 1
        fi
    done
done

echo "verified all tagged OFM images on every k3d node"
