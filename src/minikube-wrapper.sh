#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
# unRAID wipes /usr/local/bin on reboot. This wrapper puts it back on PATH
# and points minikube at pool storage.
set -euo pipefail
# shellcheck source=lib.sh
source /usr/local/emhttp/plugins/minikube/lib.sh

cmd=$(minikube_subcommand "$@" || true)
if minikube_needs_state "$cmd"; then
  minikube_resolve_storage
  export MINIKUBE_HOME="$MINIKUBE_RESOLVED_HOME"
  export KUBECONFIG="$MINIKUBE_RESOLVED_KUBECONFIG"
  mkdir -p "$MINIKUBE_HOME" "$(dirname "$KUBECONFIG")"
elif minikube_resolve_storage 2>/dev/null; then
  export MINIKUBE_HOME="$MINIKUBE_RESOLVED_HOME"
  export KUBECONFIG="$MINIKUBE_RESOLVED_KUBECONFIG"
  mkdir -p "$MINIKUBE_HOME" "$(dirname "$KUBECONFIG")"
fi
minikube_adjust_args "$(id -u)" "$@"
if [[ ${#MINIKUBE_ARGS[@]} -eq 0 ]]; then
  exec /usr/local/bin/minikube.bin
fi
exec /usr/local/bin/minikube.bin "${MINIKUBE_ARGS[@]}"
