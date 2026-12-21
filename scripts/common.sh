#!/usr/bin/env bash
# Shared settings for split build phases. Sourced, not run directly.
# v1.0.2: v1.0.1 sync filled the runner disk (No space left on device,
# runner died writing its own log). Partial/shallow sync, aggressive
# prune, disk guard that fails clean with logs instead of a dead runner.
set -euo pipefail
ROOT="${ROOT:-$PWD}"
TREE="${TREE:-$ROOT/rom}"
BRANCH="${BRANCH:-lineage-23.2}"
PATCH_COMMIT="${PATCH_COMMIT:-7bf212f449d1aa253ebc97b1ab3c4924be88effa}"
TARGET="${TARGET:-lineage_a64_bvN4-bp4a-userdebug}"
JOBS="${JOBS:-2}"
SYNC_JOBS="${SYNC_JOBS:-2}"
mkdir -p "$ROOT/logs" "$ROOT/artifact" "$ROOT/failure"

disk_free_gb() {
  df -Pk / 2>/dev/null | awk 'NR==2{printf "%d", $4/1048576}'
}

prune_runner_caches() {
  # Cheap reclaim, safe mid-build: package caches, docker, apt lists.
  sudo apt-get clean 2>/dev/null || true
  sudo rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*.deb 2>/dev/null || true
  sudo docker image prune -af 2>/dev/null || true
  rm -rf "$HOME/.cache/pip" "$HOME/.cache/yarn" 2>/dev/null || true
}

disk_guard() {
  # disk_guard <min-free-gb> <phase>: fail clean (logs still upload)
  # instead of letting the runner die on a full disk with no artifact.
  local min="$1" phase="$2" free
  free="$(disk_free_gb)"
  echo "disk-guard phase=$phase free_gb=$free min_gb=$min"
  if [ "${free:-0}" -lt "$min" ]; then
    prune_runner_caches
    free="$(disk_free_gb)"
    echo "disk-guard after prune free_gb=$free"
  fi
  if [ "${free:-0}" -lt "$min" ]; then
    echo "DISK-GUARD-FAIL phase=$phase free_gb=$free min_gb=$min" \
      | tee "$ROOT/failure/disk-guard.txt"
    df -h / || true
    du -sh "$TREE" "$ROOT" 2>/dev/null || true
    return 1
  fi
}

heartbeat() {
  ( while true; do
      sleep 60
      echo "[hb $(date -u +%H:%M:%S)] $(free -m 2>/dev/null | awk '/^Mem:/{print "mem_used_mb="$3" mem_avail_mb="$7}') disk_free_gb=$(disk_free_gb)"
    done ) &
  HB_PID=$!
  trap 'kill "$HB_PID" 2>/dev/null || true' EXIT
}

phase_banner() {
  echo "== phase: $1 $(date -u +%H:%M:%SZ) jobs=$JOBS sync_jobs=$SYNC_JOBS disk_free_gb=$(disk_free_gb) =="
  free -h || true
  df -h / || true
}
