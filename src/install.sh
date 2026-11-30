#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
# Runs on install and on every boot. /etc/group does not survive a reboot.
set -eu
# shellcheck source=lib.sh
source /usr/local/emhttp/plugins/minikube/lib.sh

# minikube looks for a group whose name starts with "libvirt". unRAID has none.
if ! getent group libvirt >/dev/null; then
  groupadd libvirt
fi
if ! id -nG root | tr ' ' '\n' | grep -qx 'libvirt'; then
  usermod -aG libvirt root
fi

install -m 0755 /boot/config/plugins/minikube/minikube /usr/local/bin/minikube.bin
install -m 0755 /boot/config/plugins/minikube/kubectl /usr/local/bin/kubectl.bin

if minikube_pool_ready; then
  state=$(minikube_state_dir || true)
  if [[ -n "$state" && ! -f "$state/.minikube/config/config.json" && ! -f "$state/config/config.json" ]]; then
    /usr/local/bin/minikube config set driver kvm2 || true
  fi
fi
exit 0
