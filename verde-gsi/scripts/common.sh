#!/usr/bin/env bash
set -euo pipefail
ROOT="${ROOT:-$PWD}"
ROM="${ROM:-$ROOT/rom}"
LOGS="${LOGS:-$ROOT/logs}"
ARTIFACT="${ARTIFACT:-$ROOT/artifact}"
PATCH_SRC="${PATCH_SRC:-$ROOT/LineageOS_gsi-patches}"
mkdir -p "$LOGS" "$ARTIFACT" "$ROOT/failure"
# shellcheck disable=SC1091
[ -f "$ROOT/verde-gsi/config.env" ] && set -a && . "$ROOT/verde-gsi/config.env" && set +a
free_gb() { df -BG --output=avail "$ROOT" | tail -1 | tr -dc '0-9'; }
disk_guard() { # phase min_gb
  local phase="$1" min="${2:-18}" free; free="$(free_gb)"
  echo "disk-guard phase=$phase free_gb=$free min_gb=$min"
  if [ "$free" -lt "$min" ]; then
    { echo "DISK-GUARD-FAIL phase=$phase free_gb=$free min_gb=$min"; df -h "$ROOT"; du -sh "$ROM" 2>/dev/null || true; } \
      | tee "$ROOT/failure/disk-guard.txt"
    return 1
  fi
}
prune_caches() {
  rm -rf "$HOME/.cache/pip" "$HOME/.cache/yarn" "$HOME/.npm" 2>/dev/null || true
  sudo apt-get clean >/dev/null 2>&1 || true
}
phase_banner() { echo "== phase: $1 $(date -u +%H:%M:%SZ) disk_free_gb=$(free_gb) =="; free -h || true; df -h "$ROOT" || true; }
