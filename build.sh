#!/usr/bin/env bash
# Copyright (c) 2026 Go Lift Technologies, LLC
set -euo pipefail
cd "$(dirname "$0")"
exec python3 hack/build.py "$@"
