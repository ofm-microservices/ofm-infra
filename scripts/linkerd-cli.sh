#!/usr/bin/env bash
set -euo pipefail

# Keep the local CLI and control plane on the same pinned Linkerd release.
# Override OFM_LINKERD_VERSION when intentionally upgrading the mesh.
version="${OFM_LINKERD_VERSION:-edge-26.12.3}"
install_root="${OFM_LINKERD_INSTALL_ROOT:-${XDG_CACHE_HOME:-$HOME/.cache}/ofm/linkerd}"
linkerd_bin="$install_root/bin/linkerd"

installed_version=""
if [[ -x "$linkerd_bin" ]]; then
    installed_version="$("$linkerd_bin" version --client 2>/dev/null | awk '/Client version:/ {print $3; exit}')"
fi

if [[ "$installed_version" != "$version" ]]; then
    if ! command -v curl >/dev/null 2>&1; then
        echo "curl is required to install the pinned Linkerd CLI" >&2
        exit 1
    fi
    installer="$(mktemp)"
    trap 'rm -f "$installer"' EXIT
    curl --proto '=https' --tlsv1.2 -fsSL https://run.linkerd.io/install-edge -o "$installer"
    LINKERD2_VERSION="$version" INSTALLROOT="$install_root" sh "$installer" >/dev/null
fi

if [[ ! -x "$linkerd_bin" ]]; then
    echo "Linkerd CLI $version was not installed at $linkerd_bin" >&2
    exit 1
fi

installed_version="$("$linkerd_bin" version --client 2>/dev/null | awk '/Client version:/ {print $3; exit}')"
if [[ "$installed_version" != "$version" ]]; then
    echo "expected Linkerd CLI $version, found ${installed_version:-unknown}" >&2
    exit 1
fi

printf '%s\n' "$linkerd_bin"
