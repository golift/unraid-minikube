#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
set -eu
state=""
if [[ -f /usr/local/emhttp/plugins/minikube/lib.sh ]]; then
  # shellcheck source=lib.sh
  source /usr/local/emhttp/plugins/minikube/lib.sh
  state=$(minikube_state_dir || true)
fi
rm -f /usr/local/bin/minikube /usr/local/bin/minikube.bin
rm -f /usr/local/bin/kubectl /usr/local/bin/kubectl.bin
rm -f /etc/profile.d/minikube.sh
rm -rf /usr/local/emhttp/plugins/minikube
rm -f /boot/config/plugins/minikube/minikube /boot/config/plugins/minikube/kubectl
rmdir /boot/config/plugins/minikube 2>/dev/null || true
echo "minikube binaries removed."
if [[ -n "$state" ]]; then
  echo "Cluster files were left in ${state}."
  echo "Install the plugin again and run 'minikube delete' to remove the VM."
fi
exit 0
