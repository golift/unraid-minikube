#!/usr/bin/env bash
# Copyright (c) 2026 Go Lift Technologies, LLC

set -euo pipefail
cd "$(dirname "$0")"
fail=0

for test_file in ./*_test.sh; do
  echo "== ${test_file}"
  if ! bash "$test_file"; then
    fail=1
  fi
done

exit "$fail"
