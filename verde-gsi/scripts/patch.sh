#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
phase_trap patch
cd "$ROM"
if [ -f LineageOS_gsi/patches/apply-patches.sh ]; then bash LineageOS_gsi/patches/apply-patches.sh . || true;
elif [ -f "$PATCH_SRC/patches/apply-patches.sh" ]; then cp -R "$PATCH_SRC" LineageOS_gsi; bash LineageOS_gsi/patches/apply-patches.sh . || true; fi
[ -d device/phh/treble ] || { echo "PATCH-FAIL TREBLE-DEVICE-MISSING device/phh/treble"; exit 1; }
bash "$ROOT/verde-gsi/scripts/prune-tree.sh" || true
disk_guard patch-done "${COMPILE_MIN_GB:-30}"
echo "patch OK target=$TARGET"
