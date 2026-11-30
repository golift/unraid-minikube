# Copyright (c) 2026 Go Lift Technologies, LLC
# Sourced by login shells. The wrappers set the same variables for non-login SSH.
# shellcheck shell=bash
if [[ -f /usr/local/emhttp/plugins/minikube/lib.sh ]]; then
  # shellcheck source=lib.sh
  source /usr/local/emhttp/plugins/minikube/lib.sh
  if minikube_pool_ready; then
    _mk_state=$(minikube_state_dir || true)
    if [[ -n "${_mk_state:-}" ]]; then
      export MINIKUBE_HOME="${MINIKUBE_HOME:-$_mk_state}"
      export KUBECONFIG="${KUBECONFIG:-$_mk_state/kubeconfig}"
    fi
    unset _mk_state
  fi
fi
