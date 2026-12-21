#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
phase_trap compile
cd "$ROM"; disk_guard compile-start "${COMPILE_MIN_GB:-30}"
if command -v ccache >/dev/null; then export USE_CCACHE=1 CCACHE_DIR="$HOME/.ccache" CCACHE_MAXSIZE=2G; else echo "ccache absent, building without"; fi
# envsetup/lunch are not nounset-safe (TOP unbound, run19): relax -u
set +u; export TOP="$ROM"
# shellcheck disable=SC1091
source build/envsetup.sh
lunch "$TARGET" || breakfast a64_bvN || lunch lineage_a64_bvN-userdebug
set -u
make -j2 systemimage
IMG=$(bash "$ROOT/verde-gsi/scripts/find-systemimage.sh" "$ROM")
echo "$IMG" > "$LOGS/systemimage-path.txt"
test -s "$IMG"
echo "compile OK systemimage=$IMG"
