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

minikube_adjust_args 0 --profile=test start
assert_eq "${MINIKUBE_ARGS[*]}" "--profile=test start --force" "an attached profile flag still gains --force"

minikube_adjust_args 0 -p test start --cpus=2
assert_eq "${MINIKUBE_ARGS[*]}" "-p test start --force --cpus=2" "a profile value still gains --force after start"

minikube_adjust_args 0 -p test start --force
assert_eq "${MINIKUBE_ARGS[*]}" "-p test start --force" "force after a profile flag is kept"

minikube_adjust_args 0 -p test version
assert_eq "${MINIKUBE_ARGS[*]}" "-p test version" "a profile flag on another command is unchanged"

assert_eq "$(minikube_subcommand --profile=test start)" "start" "subcommand follows an attached profile flag"
assert_eq "$(minikube_subcommand -p test status)" "status" "subcommand follows a profile value"
assert_eq "$(minikube_subcommand --user root -v 2 config view)" "config" "subcommand follows value-taking flags"
if minikube_subcommand --help >/dev/null 2>&1; then
  echo "FAIL: flags alone are not a subcommand" >&2
  exit 1
fi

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

assert_eq "$(kubectl_release_for_minor "1.37" "v1.37.3")" "v1.37.3" "stable file selects the patch release"
assert_eq "$(kubectl_release_for_minor "1.37" $'v1.37.3\r\n')" "v1.37.3" "stable file tolerates a trailing CR"
if kubectl_release_for_minor "1.37" "v1.36.0" >/dev/null 2>&1; then
  echo "FAIL: a different Kubernetes minor should be rejected" >&2
  exit 1
fi
if kubectl_release_for_minor "1.37" "" >/dev/null 2>&1; then
  echo "FAIL: an empty stable file should be rejected" >&2
  exit 1
fi

echo "argument and version tests ok"
