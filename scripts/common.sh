#!/usr/bin/env bash
# Shared settings for split build phases. Sourced, not run directly.
# v1.0.1: runner was killed inside one monolithic step (full parallelism
# sync/compile on a 16 GB runner) and the failure-log upload never ran.
# Phases are separate workflow steps now, parallelism/memory are capped,
# and logs upload with if: always() after phases and at the end.
set -euo pipefail
ROOT="${ROOT:-$PWD}"
TREE="${TREE:-$ROOT/rom}"
BRANCH="${BRANCH:-lineage-23.2}"
PATCH_COMMIT="${PATCH_COMMIT:-7bf212f449d1aa253ebc97b1ab3c4924be88effa}"
TARGET="${TARGET:-lineage_a64_bvN4-bp4a-userdebug}"
# Cap parallelism: 4 vCPU / 16 GB runner OOM-kills Soong+ninja at -j4.
JOBS="${JOBS:-2}"
SYNC_JOBS="${SYNC_JOBS:-2}"
mkdir -p "$ROOT/logs" "$ROOT/artifact" "$ROOT/failure"

heartbeat() {
  # One line a minute so a killed step shows where/when it died.
  ( while true; do
      sleep 60
      echo "[hb $(date -u +%H:%M:%S)] $(free -m 2>/dev/null | awk '/^Mem:/{print "mem_used_mb="$3" mem_avail_mb="$7}') $(df -h / 2>/dev/null | awk 'NR==2{print "disk_avail="$4}')"
    done ) &
  HB_PID=$!
  trap 'kill "$HB_PID" 2>/dev/null || true' EXIT
}

phase_banner() {
  echo "== phase: $1 $(date -u +%H:%M:%SZ) jobs=$JOBS sync_jobs=$SYNC_JOBS =="
  free -h || true
  df -h / || true
}
