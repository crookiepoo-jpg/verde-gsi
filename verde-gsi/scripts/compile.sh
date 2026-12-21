#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/common.sh"
phase_banner "compile systemimage -j2"
disk_guard compile-start 20
cd "$ROM"
export USE_CCACHE=1 CCACHE_DIR="${CCACHE_DIR:-$ROOT/.ccache}"
command -v ccache >/dev/null && ccache -M 2G >/dev/null 2>&1 || true
# shellcheck disable=SC1091
. build/envsetup.sh
lunch "$LUNCH_TARGET"
WITHOUT_CHECK_API=true make -j2 systemimage
IMG="$(bash "$ROOT/verde-gsi/scripts/find-systemimage.sh" "$ROM")" || {
  mkdir -p "$ROOT/failure"; find out -maxdepth 4 -type d > "$ROOT/failure/no-systemimage.txt" 2>/dev/null || true
  echo "NO-SYSTEMIMAGE"; exit 1; }
test -s "$IMG"
echo "$IMG" > "$LOGS/systemimage-path.txt"
echo "compile OK systemimage=$IMG free_gb=$(free_gb)"
