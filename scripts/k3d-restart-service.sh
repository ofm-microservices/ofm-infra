#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 <service-name>" >&2
  exit 1
fi

service="$1"

just k3d-build-images "$service"
image_tag="${OFM_K3S_IMAGE_TAG:-$(bash "$(dirname "${BASH_SOURCE[0]}")/k3d-image-tag.sh")}"
cluster="${OFM_K3D_CLUSTER:-ofm}"
namespace="${OFM_K3D_NAMESPACE:-ofm}"
kubeconfig="${OFM_K3D_KUBECONFIG:-$HOME/.kube/k3d-ofm.yaml}"
k3d image import -c "$cluster" "ofm/${service}:${image_tag}"

if [[ "$service" == "load-test-service" ]]; then
  k3d image import -c "$cluster" "ofm/k6-full-system:${image_tag}"
  repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
  release="${OFM_K3D_RELEASE:-ofm}"
  helm --kubeconfig "$kubeconfig" upgrade --install "$release" "$repo_root/ofm-infra/helm/ofm" \
    --namespace "$namespace" \
    --reuse-values \
    --set-string loadTestService.enabled=true \
    --set-string loadTestService.image="ofm/load-test-service:${image_tag}" \
    --set-string loadTestService.k6Image="ofm/k6-full-system:${image_tag}" \
    --set-string loadTestService.imagePullPolicy=Never \
    --server-side=true \
    --force-conflicts \
    --take-ownership
  kubectl --kubeconfig "$kubeconfig" -n "$namespace" rollout status deploy/load-test-service --timeout=120s
  exit 0
fi

if [[ "$service" == "api-gateway" ]]; then
  repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
  release="${OFM_K3D_RELEASE:-ofm}"
  helm --kubeconfig "$kubeconfig" upgrade --install "$release" "$repo_root/ofm-infra/helm/ofm" \
    --namespace "$namespace" \
    --reuse-values \
    --set-string services.api-gateway.image="ofm/api-gateway:${image_tag}" \
    --server-side=true \
    --force-conflicts \
    --take-ownership
  kubectl --kubeconfig "$kubeconfig" -n "$namespace" rollout status deploy/api-gateway --timeout=120s
  exit 0
fi

kubectl --kubeconfig "$kubeconfig" -n "$namespace" rollout restart "deploy/${service}"
