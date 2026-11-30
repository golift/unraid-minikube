#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
set -euo pipefail
# shellcheck source=lib.sh
source /usr/local/emhttp/plugins/minikube/lib.sh

if [[ -n "${KUBECONFIG:-}" ]]; then
  if ! minikube_on_pool "$(dirname "$KUBECONFIG")"; then
    echo "kubectl: KUBECONFIG is not on a mounted pool (${KUBECONFIG}); unset it or start the array" >&2
    exit 1
  fi
elif minikube_resolve_storage 2>/dev/null; then
  export KUBECONFIG="$MINIKUBE_RESOLVED_KUBECONFIG"
fi
exec /usr/local/bin/kubectl.bin "$@"
