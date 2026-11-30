#!/usr/bin/env bash
# Copyright (c) 2026 Go Lift Technologies, LLC
# Refresh versions.env from the newest minikube release and the kubectl release
# for the Kubernetes version that minikube uses by default.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=../src/version.sh
source src/version.sh

apply=0
if [[ "${1:-}" == "--apply" ]]; then
  apply=1
fi

token="${GITHUB_TOKEN:-${GH_TOKEN:-}}"

curl_get() {
  if [[ -n "$token" ]]; then
    curl -fsSL -H "Authorization: Bearer ${token}" -H "Accept: application/vnd.github+json" "$@"
  else
    curl -fsSL -H "Accept: application/vnd.github+json" "$@"
  fi
}

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

set_env() {
  python3 - "$1" "$2" "$3" << 'PY'
import pathlib
import sys

path, key, value = sys.argv[1:]
file = pathlib.Path(path)
lines = file.read_text(encoding="utf-8").splitlines()
found = False
out = []
for line in lines:
    if line.startswith(key + "="):
        out.append(f"{key}={value}")
        found = True
    else:
        out.append(line)
if not found:
    sys.exit(f"versions.env is missing {key}")
file.write_text("\n".join(out) + "\n", encoding="utf-8")
PY
}

env_value() {
  # shellcheck source=../versions.env
  source versions.env
  printf '%s\n' "${!1}"
}

latest_minikube=$(
  curl_get https://api.github.com/repos/kubernetes/minikube/releases/latest |
    python3 -c 'import json,sys; print(json.load(sys.stdin)["tag_name"])'
)
case "$latest_minikube" in
  v[0-9]*) ;;
  *)
    echo "unexpected minikube tag: ${latest_minikube}" >&2
    exit 1
    ;;
esac

k8s_default=$(
  curl -fsSL "https://raw.githubusercontent.com/kubernetes/minikube/${latest_minikube}/pkg/minikube/constants/constants.go" |
    sed -n 's/^[[:space:]]*DefaultKubernetesVersion = "\(v[0-9][0-9.]*\)".*/\1/p' |
    head -n 1
)
if [[ -z "$k8s_default" ]]; then
  echo "could not read DefaultKubernetesVersion from ${latest_minikube}" >&2
  exit 1
fi
minor=${k8s_default#v}
minor=${minor%.*}
kubectl_version="$k8s_default"
if stable=$(curl -fsSL "https://dl.k8s.io/release/stable-${minor}.txt"); then
  stable=${stable//$'\r'/}
  stable=${stable//$'\n'/}
  case "$stable" in
    "v${minor}".*) kubectl_version="$stable" ;;
  esac
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

curl -fsSL -o "$work/minikube" \
  "https://github.com/kubernetes/minikube/releases/download/${latest_minikube}/minikube-linux-amd64"
curl -fsSL -o "$work/minikube.sha256" \
  "https://github.com/kubernetes/minikube/releases/download/${latest_minikube}/minikube-linux-amd64.sha256"
minikube_sha=$(sha256_file "$work/minikube")
published=$(awk '{print $1}' "$work/minikube.sha256")
if [[ "$minikube_sha" != "$published" ]]; then
  echo "minikube checksum mismatch: ${minikube_sha} != ${published}" >&2
  exit 1
fi

curl -fsSL -o "$work/kubectl" \
  "https://dl.k8s.io/release/${kubectl_version}/bin/linux/amd64/kubectl"
curl -fsSL -o "$work/kubectl.sha256" \
  "https://dl.k8s.io/release/${kubectl_version}/bin/linux/amd64/kubectl.sha256"
kubectl_sha=$(sha256_file "$work/kubectl")
published=$(awk '{print $1}' "$work/kubectl.sha256")
if [[ "$kubectl_sha" != "$published" ]]; then
  echo "kubectl checksum mismatch: ${kubectl_sha} != ${published}" >&2
  exit 1
fi

current_minikube=$(env_value MINIKUBE_VERSION)
current_minikube_sha=$(env_value MINIKUBE_SHA256)
current_kubectl=$(env_value KUBECTL_VERSION)
current_kubectl_sha=$(env_value KUBECTL_SHA256)
current_plugin=$(env_value PLUGIN_VERSION)

if [[ "$current_minikube" == "$latest_minikube" && "$current_minikube_sha" == "$minikube_sha" && "$current_kubectl" == "$kubectl_version" && "$current_kubectl_sha" == "$kubectl_sha" ]]; then
  echo "pins already match minikube ${latest_minikube} and kubectl ${kubectl_version}"
  exit 0
fi

plugin_version=$(next_plugin_version "$current_plugin" "$(date -u +%Y.%m.%d)")
echo "minikube ${current_minikube} -> ${latest_minikube}"
echo "kubectl ${current_kubectl} -> ${kubectl_version}"
echo "plugin ${current_plugin} -> ${plugin_version}"

if [[ "$apply" -ne 1 ]]; then
  echo "re-run with --apply to update versions.env and minikube.plg"
  exit 0
fi

set_env versions.env PLUGIN_VERSION "$plugin_version"
set_env versions.env MINIKUBE_VERSION "$latest_minikube"
set_env versions.env MINIKUBE_SHA256 "$minikube_sha"
set_env versions.env KUBECTL_VERSION "$kubectl_version"
set_env versions.env KUBECTL_SHA256 "$kubectl_sha"
./build.sh
echo "updated versions.env and minikube.plg"
