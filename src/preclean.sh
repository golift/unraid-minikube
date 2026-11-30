#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
# Drop generated files so an upgrade replaces them. unRAID otherwise keeps
# an existing file when the new .plg entry has no checksum.
set -eu
rm -f /usr/local/bin/minikube /usr/local/bin/kubectl
rm -f /etc/profile.d/minikube.sh
rm -rf /usr/local/emhttp/plugins/minikube
exit 0
