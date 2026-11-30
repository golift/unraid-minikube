#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
set -euo pipefail
# shellcheck source=lib.sh
source /usr/local/emhttp/plugins/minikube/lib.sh

if minikube_pool_ready; then
  state=$(minikube_state_dir)
  export KUBECONFIG="${KUBECONFIG:-$state/kubeconfig}"
fi
exec /usr/local/bin/kubectl.bin "$@"
