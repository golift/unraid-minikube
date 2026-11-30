#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
# unRAID plugin versions are ordered with strcmp, not semantic version.

version_gt() {
  local LC_ALL=C
  [[ "$1" > "$2" ]]
}

# next_plugin_version CURRENT TODAY
# TODAY is YYYY.MM.DD. The result is strictly greater than CURRENT under strcmp.
next_plugin_version() {
  local current="$1"
  local today="$2"
  local candidate="$today"
  local n=0
  while ! version_gt "$candidate" "$current"; do
    n=$((n + 1))
    candidate="${today}.${n}"
    if [[ "$n" -gt 20 ]]; then
      echo "could not find a plugin version greater than ${current}" >&2
      return 1
    fi
  done
  printf '%s\n' "$candidate"
}

# kubectl_release_for_minor MINOR BODY
# BODY is the contents of https://dl.k8s.io/release/stable-<MINOR>.txt.
# A missing file or a different minor is an error, so a refresh cannot publish an older kubectl.
kubectl_release_for_minor() {
  local minor="$1"
  local stable="$2"
  stable=${stable//$'\r'/}
  stable=${stable//$'\n'/}
  case "$stable" in
    "v${minor}".*)
      printf '%s\n' "$stable"
      ;;
    *)
      echo "stable-${minor}.txt returned '${stable}', expected v${minor}.*" >&2
      return 1
      ;;
  esac
}
