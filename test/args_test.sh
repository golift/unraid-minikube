#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=../src/lib.sh
source "$ROOT/src/lib.sh"
# shellcheck source=../src/version.sh
source "$ROOT/src/version.sh"

assert_eq() {
  local got="$1"
  local want="$2"
  local msg="${3:-values differ}"
  if [[ "$got" != "$want" ]]; then
    printf 'FAIL: %s\n  got:  [%s]\n  want: [%s]\n' "$msg" "$got" "$want" >&2
    exit 1
  fi
}

minikube_adjust_args 0 start --driver=kvm2
assert_eq "${MINIKUBE_ARGS[*]}" "start --force --driver=kvm2" "root start gains --force"

minikube_adjust_args 0 start --force --driver=kvm2
assert_eq "${MINIKUBE_ARGS[*]}" "start --force --driver=kvm2" "existing --force is kept"

minikube_adjust_args 0 start -f
assert_eq "${MINIKUBE_ARGS[*]}" "start -f" "short force flag is kept"

minikube_adjust_args 1000 start --cpus=2
assert_eq "${MINIKUBE_ARGS[*]}" "start --cpus=2" "non-root start is unchanged"

minikube_adjust_args 0 version
assert_eq "${MINIKUBE_ARGS[*]}" "version" "other commands are unchanged"

minikube_adjust_args 0
assert_eq "${#MINIKUBE_ARGS[@]}" "0" "no arguments stay empty"

if version_gt "2026.11.30.2" "2026.11.30.1"; then
  :
else
  echo "FAIL: 2026.11.30.2 should be greater than 2026.11.30.1" >&2
  exit 1
fi
if version_gt "2026.11.30.1" "2026.11.30.2"; then
  echo "FAIL: older plugin version compared as newer" >&2
  exit 1
fi
if version_gt "2026.12.01" "2026.11.30.2"; then
  :
else
  echo "FAIL: a later date should sort after a suffixed version" >&2
  exit 1
fi
if version_gt "2026.11.30" "2026.11.30"; then
  echo "FAIL: equal versions should not compare greater" >&2
  exit 1
fi
assert_eq "$(next_plugin_version "2026.11.30.1" "2026.11.30")" "2026.11.30.2" "suffix increments on the same day"
assert_eq "$(next_plugin_version "2026.11.30.2" "2026.12.01")" "2026.12.01" "a new day needs no suffix"

echo "argument and version tests ok"
