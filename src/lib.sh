#!/bin/bash
# Copyright (c) 2026 Go Lift Technologies, LLC
# Shared path and argument helpers. MINIKUBE_FAKE_ROOT redirects /mnt and /boot for tests.

minikube_root() {
  printf '%s' "${MINIKUBE_FAKE_ROOT:-}"
}

# minikube_cfg_value FILE KEY prints the last KEY=value, without quotes or CR.
minikube_cfg_value() {
  local file="$1"
  local key="$2"
  local line val
  [[ -f "$file" ]] || return 1
  line=$(grep -E "^[[:space:]]*${key}=" "$file" | tail -n 1) || return 1
  [[ -n "$line" ]] || return 1
  val=${line#*=}
  val=${val%$'\r'}
  case "$val" in
    \"*\")
      val=${val#\"}
      val=${val%\"}
      ;;
    \'*\')
      val=${val#\'}
      val=${val%\'}
      ;;
  esac
  [[ -n "$val" ]] || return 1
  printf '%s\n' "$val"
}

# A path counts as usable storage. Tests treat any directory as mounted.
minikube_is_mounted() {
  local path="$1"
  [[ -d "$path" ]] || return 1
  if [[ -n "${MINIKUBE_FAKE_ROOT:-}" ]]; then
    return 0
  fi
  mountpoint -q "$path"
}

minikube_skip_pool() {
  case "$1" in
    user | user0 | disks | remotes | addons | rootshare) return 0 ;;
    *) return 1 ;;
  esac
}

# Pool that should hold a new cluster: the appdata pool, else cache, else the first mounted pool.
minikube_pool_name() {
  local root="$1"
  local share="$root/boot/config/shares/appdata.cfg"
  local pool=""
  local cfg name
  if [[ -f "$share" ]]; then
    pool=$(minikube_cfg_value "$share" shareCachePool || true)
  fi
  if [[ -n "$pool" ]] && minikube_is_mounted "$root/mnt/$pool"; then
    printf '%s\n' "$pool"
    return 0
  fi
  if minikube_is_mounted "$root/mnt/cache"; then
    printf '%s\n' cache
    return 0
  fi
  for cfg in "$root"/boot/config/pools/*.cfg; do
    [[ -f "$cfg" ]] || continue
    name=$(basename "$cfg" .cfg)
    if minikube_skip_pool "$name"; then
      continue
    fi
    if minikube_is_mounted "$root/mnt/$name"; then
      printf '%s\n' "$name"
      return 0
    fi
  done
  return 1
}

minikube_pool_of() {
  local root="$1"
  local path="$2"
  local rel pool
  rel=${path#"$root"}
  pool=${rel#/mnt/}
  pool=${pool%%/*}
  printf '%s\n' "$pool"
}

# An existing cluster directory, skipping the shfs user share so the qcow2 is not opened through the mover.
minikube_existing_state() {
  local root="$1"
  local d pool
  local -a found=()
  for d in "$root"/mnt/*/minikube "$root"/mnt/*/appdata/minikube; do
    [[ -d "$d/.minikube" ]] || continue
    if [[ ! -f "$d/.minikube/config/config.json" && ! -d "$d/.minikube/machines" ]]; then
      continue
    fi
    pool=$(minikube_pool_of "$root" "$d")
    if minikube_skip_pool "$pool"; then
      continue
    fi
    found+=("$d")
  done
  [[ ${#found[@]} -gt 0 ]] || return 1

  local prefer=""
  local -a preferred=()
  prefer=$(minikube_pool_name "$root" 2>/dev/null || true)
  if [[ -n "$prefer" ]]; then
    for d in "${found[@]}"; do
      pool=$(minikube_pool_of "$root" "$d")
      if [[ "$pool" == "$prefer" ]]; then
        preferred+=("$d")
      fi
    done
    if [[ ${#preferred[@]} -gt 0 ]]; then
      found=("${preferred[@]}")
    fi
  fi

  printf '%s\n' "${found[@]}" | LC_ALL=C sort | head -n 1
}

# Parent directory of the .minikube data. minikube appends /.minikube itself.
minikube_state_dir() {
  local root
  root=$(minikube_root)
  local cfg="$root/boot/config/plugins/minikube/minikube.cfg"
  local override=""
  local existing=""
  local pool
  if [[ -f "$cfg" ]]; then
    override=$(minikube_cfg_value "$cfg" STATE_DIR || true)
  fi
  if [[ -n "$override" ]]; then
    printf '%s\n' "$override"
    return 0
  fi
  existing=$(minikube_existing_state "$root" || true)
  if [[ -n "$existing" ]]; then
    printf '%s\n' "$existing"
    return 0
  fi
  pool=$(minikube_pool_name "$root") || return 1
  printf '%s\n' "$root/mnt/$pool/minikube"
}

minikube_pool_ready() {
  local state parent
  state=$(minikube_state_dir) || return 1
  parent=$(dirname "$state")
  if minikube_is_mounted "$parent"; then
    return 0
  fi
  parent=$(dirname "$parent")
  case "$parent" in
    /mnt/*) minikube_is_mounted "$parent" ;;
    *) return 1 ;;
  esac
}

minikube_needs_state() {
  case "$1" in
    start | stop | delete | config | status | dashboard | service | tunnel | addons | image | cp | ssh | node | update-context | ip | mount)
      return 0
      ;;
    *) return 1 ;;
  esac
}

# minikube_adjust_args UID ARG... sets MINIKUBE_ARGS.
# unRAID's shell is root. minikube refuses that unless --force is present.
minikube_adjust_args() {
  local uid="$1"
  shift
  # Read by src/minikube-wrapper.sh after this function returns.
  # shellcheck disable=SC2034
  MINIKUBE_ARGS=("$@")
  local cmd="${1:-}"
  local arg
  [[ "$uid" == "0" && "$cmd" == "start" ]] || return 0
  for arg in "$@"; do
    if [[ "$arg" == "--force" || "$arg" == "-f" ]]; then
      return 0
    fi
  done
  # shellcheck disable=SC2034
  MINIKUBE_ARGS=("$1" --force)
  if [[ $# -gt 1 ]]; then
    # shellcheck disable=SC2034
    MINIKUBE_ARGS=("$1" --force "${@:2}")
  fi
}
