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

# A path counts as usable storage. Tests mark a fake mount with a .mountpoint file.
minikube_is_mounted() {
  local path="$1"
  [[ -d "$path" ]] || return 1
  if [[ -n "${MINIKUBE_FAKE_ROOT:-}" ]]; then
    [[ -e "$path/.mountpoint" ]]
    return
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

# True when PATH is a mounted pool or a directory under one.
# The check starts at PATH, so STATE_DIR="/mnt/cache" counts. /mnt itself does not.
minikube_on_pool() {
  local root path
  root=$(minikube_root)
  path="$1"
  [[ -n "$path" ]] || return 1
  while [[ "$path" == "${root}/mnt/"* ]]; do
    if minikube_is_mounted "$path"; then
      return 0
    fi
    path=$(dirname "$path")
  done
  return 1
}

# True when the state directory sits on a mounted pool, including nested paths
# such as /mnt/cache/team/clusters/minikube.
minikube_pool_ready() {
  local state
  state=$(minikube_state_dir) || return 1
  minikube_on_pool "$state"
}

# minikube_resolve_storage sets MINIKUBE_RESOLVED_HOME and MINIKUBE_RESOLVED_KUBECONFIG.
# Inherited values are kept only when they already sit on a mounted pool, so a shell
# that outlives an array restart cannot recreate the cluster on the rootfs.
minikube_resolve_storage() {
  local state home kube
  state=$(minikube_state_dir || true)
  home="${MINIKUBE_HOME:-$state}"
  if [[ -z "$home" ]] || ! minikube_on_pool "$home"; then
    if [[ -n "${MINIKUBE_HOME:-}" ]]; then
      echo "minikube: MINIKUBE_HOME is not on a mounted pool (${MINIKUBE_HOME}); unset it or start the array" >&2
    else
      echo "minikube: no pool is mounted yet; start the array first" >&2
    fi
    return 1
  fi
  kube="${KUBECONFIG:-$home/kubeconfig}"
  if ! minikube_on_pool "$(dirname "$kube")"; then
    echo "minikube: KUBECONFIG is not on a mounted pool (${KUBECONFIG:-$kube}); unset it or start the array" >&2
    return 1
  fi
  # Read by the minikube and kubectl wrappers after this function returns.
  # shellcheck disable=SC2034
  MINIKUBE_RESOLVED_HOME="$home"
  # shellcheck disable=SC2034
  MINIKUBE_RESOLVED_KUBECONFIG="$kube"
}

# Global options that take the next argument. --flag=value is separate.
# minikube persistent flags: --profile/-p, --bootstrapper/-b, --user.
# klog flags registered on the same command: -v and the log_* options.
minikube_flag_wants_value() {
  case "$1" in
    -p | --profile | -b | --bootstrapper | --user | -v | --v | --log_backtrace_at | --log_dir | --log_file | --log_file_max_size | --stderrthreshold | --vmodule)
      return 0
      ;;
  esac
  return 1
}

# minikube_subcommand ARG... prints the subcommand after leading global options.
minikube_subcommand() {
  local arg want=0
  for arg in "$@"; do
    if [[ "$want" -eq 1 ]]; then
      want=0
      continue
    fi
    case "$arg" in
      --) return 1 ;;
      -*=*) continue ;;
      -*)
        if minikube_flag_wants_value "$arg"; then
          want=1
        fi
        continue
        ;;
      *)
        printf '%s\n' "$arg"
        return 0
        ;;
    esac
  done
  return 1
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
  local cmd="" arg want=0
  local -a rebuilt=()
  cmd=$(minikube_subcommand "$@") || true
  [[ "$uid" == "0" && "$cmd" == "start" ]] || return 0
  for arg in "$@"; do
    if [[ "$arg" == "--force" || "$arg" == "-f" ]]; then
      return 0
    fi
  done
  # --force belongs to start, so it has to follow that word, not a leading --profile.
  for arg in "$@"; do
    if [[ "$want" -eq 1 ]]; then
      rebuilt+=("$arg")
      want=0
      continue
    fi
    case "$arg" in
      -*=*) rebuilt+=("$arg") ;;
      -*)
        rebuilt+=("$arg")
        if minikube_flag_wants_value "$arg"; then
          want=1
        fi
        ;;
      start) rebuilt+=("start" "--force") ;;
      *) rebuilt+=("$arg") ;;
    esac
  done
  # shellcheck disable=SC2034
  MINIKUBE_ARGS=("${rebuilt[@]}")
}
