#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
set -euo pipefail
cd "$(dirname "$0")/.."
set -a
# shellcheck source=../versions.env
source versions.env
set +a

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
./build.sh "$tmp"

if ! cmp -s "$tmp" minikube.plg; then
  echo "FAIL: minikube.plg does not match build.sh output. Run ./build.sh and commit it." >&2
  diff -u minikube.plg "$tmp" || true
  exit 1
fi

xmllint --noout minikube.plg plugins/minikube.xml ca_profile.xml

MINIKUBE_VERSION="$MINIKUBE_VERSION" \
  KUBECTL_VERSION="$KUBECTL_VERSION" \
  PLUGIN_VERSION="$PLUGIN_VERSION" \
  MINIKUBE_SHA256="$MINIKUBE_SHA256" \
  KUBECTL_SHA256="$KUBECTL_SHA256" \
  python3 - "$tmp" << 'PY'
import os
import pathlib
import sys

text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
required = [
    os.environ["MINIKUBE_VERSION"],
    os.environ["KUBECTL_VERSION"],
    os.environ["PLUGIN_VERSION"],
    os.environ["MINIKUBE_SHA256"],
    os.environ["KUBECTL_SHA256"],
    "https://github.com/golift/unraid-minikube/issues",
    "https://raw.githubusercontent.com/golift/unraid-minikube/main/minikube.plg",
    "groupadd libvirt",
    "minikube_skip_pool",
]
missing = [item for item in required if item not in text]
if missing:
    sys.exit("generated plugin is missing: " + ", ".join(missing))
PY

if grep -E -n -R --exclude-dir=.git 'slvr|192\.168\.|golift\.tv' \
  minikube.plg src hack README.md ca_profile.xml plugins .github; then
  echo "FAIL: local network details leaked into the repo" >&2
  exit 1
fi

echo "plugin xml ok"
