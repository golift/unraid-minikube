#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=../src/lib.sh
source "$ROOT/src/lib.sh"

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

assert_eq() {
  local got="$1"
  local want="$2"
  local msg="${3:-values differ}"
  if [[ "$got" != "$want" ]]; then
    printf 'FAIL: %s\n  got:  %s\n  want: %s\n' "$msg" "$got" "$want" >&2
    exit 1
  fi
}

new_root() {
  local root
  root=$(mktemp -d)
  mkdir -p "$root/boot/config/shares" "$root/boot/config/pools" "$root/mnt"
  printf '%s\n' "$root"
}

write_share() {
  local root="$1"
  local pool="$2"
  printf 'shareCachePool="%s"\r\n' "$pool" > "$root/boot/config/shares/appdata.cfg"
}

add_pool() {
  local root="$1"
  local name="$2"
  mkdir -p "$root/mnt/$name" "$root/boot/config/pools"
  touch "$root/mnt/$name/.mountpoint"
  printf 'diskFsProfile="auto"\n' > "$root/boot/config/pools/$name.cfg"
}

seed_state() {
  local dir="$1"
  mkdir -p "$dir/.minikube/config" "$dir/.minikube/machines"
  printf '{}\n' > "$dir/.minikube/config/config.json"
}

ROOT=$(new_root)
trap 'rm -rf "$ROOT"' EXIT
export MINIKUBE_FAKE_ROOT="$ROOT"

add_pool "$ROOT" cache
add_pool "$ROOT" tank
write_share "$ROOT" cache
assert_eq "$(minikube_state_dir)" "$ROOT/mnt/cache/minikube" "new install uses the appdata pool"

write_share "$ROOT" ""
assert_eq "$(minikube_pool_name "$ROOT")" "cache" "empty share pool falls back to cache"

write_share "$ROOT" tank
rm -rf "${ROOT:?}/mnt/cache"
assert_eq "$(minikube_state_dir)" "$ROOT/mnt/tank/minikube" "uses the mounted appdata pool"

mkdir -p "$ROOT/mnt/cache"
touch "$ROOT/mnt/cache/.mountpoint"
seed_state "$ROOT/mnt/cache/appdata/minikube"
seed_state "$ROOT/mnt/user/appdata/minikube"
write_share "$ROOT" cache
assert_eq "$(minikube_state_dir)" "$ROOT/mnt/cache/appdata/minikube" "existing pool state beats the user share"

seed_state "$ROOT/mnt/tank/appdata/minikube"
assert_eq "$(minikube_state_dir)" "$ROOT/mnt/cache/appdata/minikube" "preferred pool wins when both have state"

rm -rf "$ROOT/mnt/cache/appdata" "$ROOT/mnt/tank/appdata" "$ROOT/mnt/user"
mkdir -p "$ROOT/boot/config/plugins/minikube"
printf 'STATE_DIR="%s/custom/minikube"\n' "$ROOT" > "$ROOT/boot/config/plugins/minikube/minikube.cfg"
assert_eq "$(minikube_state_dir)" "$ROOT/custom/minikube" "config file overrides discovery"
if minikube_pool_ready; then
  fail "a configured path outside /mnt is not a mounted pool"
fi

printf 'STATE_DIR="%s/mnt/cache/team/clusters/minikube"\n' "$ROOT" > "$ROOT/boot/config/plugins/minikube/minikube.cfg"
mkdir -p "$ROOT/mnt/cache/team/clusters"
minikube_pool_ready || fail "a nested state dir should use the pool mount"
rm "$ROOT/mnt/cache/.mountpoint"
if minikube_pool_ready; then
  fail "a nested state dir should fail when the pool is not mounted"
fi
mkdir -p "$ROOT/mnt/cache/team"
touch "$ROOT/mnt/cache/team/.mountpoint"
minikube_pool_ready || fail "a mounted ancestor above the state dir should count"

touch "$ROOT/mnt/cache/.mountpoint"
printf 'STATE_DIR="%s/mnt/cache"\n' "$ROOT" > "$ROOT/boot/config/plugins/minikube/minikube.cfg"
minikube_pool_ready || fail "the pool mount itself is a valid state dir"
printf 'STATE_DIR="%s/mnt"\n' "$ROOT" > "$ROOT/boot/config/plugins/minikube/minikube.cfg"
if minikube_pool_ready; then
  fail "/mnt is not a pool"
fi

rm -f "$ROOT/boot/config/plugins/minikube/minikube.cfg"
unset MINIKUBE_HOME KUBECONFIG
minikube_resolve_storage
assert_eq "$MINIKUBE_RESOLVED_HOME" "$ROOT/mnt/cache/minikube" "default home follows the mounted pool"
assert_eq "$MINIKUBE_RESOLVED_KUBECONFIG" "$ROOT/mnt/cache/minikube/kubeconfig" "default kubeconfig follows that home"

export MINIKUBE_HOME="$ROOT/mnt/cache/appdata/minikube"
rm "$ROOT/mnt/cache/.mountpoint"
if minikube_resolve_storage 2>/dev/null; then
  fail "an inherited home on an unmounted pool must be rejected"
fi
touch "$ROOT/mnt/cache/.mountpoint"
minikube_resolve_storage
assert_eq "$MINIKUBE_RESOLVED_HOME" "$ROOT/mnt/cache/appdata/minikube" "an inherited home on a mounted pool is kept"

export KUBECONFIG="$ROOT/ram/kubeconfig"
if minikube_resolve_storage 2>/dev/null; then
  fail "an inherited kubeconfig off the pool must be rejected"
fi
unset MINIKUBE_HOME KUBECONFIG

rm -f "$ROOT/boot/config/plugins/minikube/minikube.cfg"
rm -rf "${ROOT:?}/mnt"
if minikube_state_dir >/dev/null 2>&1; then
  fail "state dir should fail when no pool is mounted"
fi

echo "state tests ok"
