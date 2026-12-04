#!/usr/bin/env bash
set -euo pipefail

cluster="${OFM_K3D_CLUSTER:-ofm}"

if k3d cluster list | awk 'NR > 1 {print $1}' | grep -qx "$cluster"; then
    k3d cluster stop "$cluster"
    echo "k3d cluster '$cluster' stopped; its images and persistent volumes were preserved"
fi
