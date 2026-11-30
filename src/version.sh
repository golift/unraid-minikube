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
