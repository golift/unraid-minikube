#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
# unRAID wipes /usr/local/bin on reboot. This wrapper puts it back on PATH
# and points minikube at pool storage.
set -euo pipefail
# shellcheck source=lib.sh
source /usr/local/emhttp/plugins/minikube/lib.sh

cmd=$(minikube_subcommand "$@" || true)
if minikube_needs_state "$cmd"; then
  if ! minikube_pool_ready; then
    echo "minikube: no pool is mounted yet; start the array first" >&2
    exit 1
  fi
fi
if minikube_pool_ready; then
  state=$(minikube_state_dir)
  export MINIKUBE_HOME="${MINIKUBE_HOME:-$state}"
  export KUBECONFIG="${KUBECONFIG:-$state/kubeconfig}"
  mkdir -p "$MINIKUBE_HOME" "$(dirname "$KUBECONFIG")"
fi
minikube_adjust_args "$(id -u)" "$@"
if [[ ${#MINIKUBE_ARGS[@]} -eq 0 ]]; then
  exec /usr/local/bin/minikube.bin
fi
exec /usr/local/bin/minikube.bin "${MINIKUBE_ARGS[@]}"
