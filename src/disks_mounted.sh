#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
# Array disks are mounted. Record the kvm2 default once state can live on a pool.
if [[ ! -f /usr/local/emhttp/plugins/minikube/lib.sh || ! -x /usr/local/bin/minikube ]]; then
  exit 0
fi
# shellcheck source=lib.sh
source /usr/local/emhttp/plugins/minikube/lib.sh
state=$(minikube_state_dir || true)
if [[ -z "$state" ]]; then
  exit 0
fi
if [[ ! -f "$state/.minikube/config/config.json" && ! -f "$state/config/config.json" ]]; then
  /usr/local/bin/minikube config set driver kvm2 || true
fi
exit 0
