#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
phase_trap compile
cd "$ROM"; disk_guard compile-start "${COMPILE_MIN_GB:-30}"
if command -v ccache >/dev/null; then export USE_CCACHE=1 CCACHE_DIR="$HOME/.ccache" CCACHE_MAXSIZE=2G; else echo "ccache absent, building without"; fi
# envsetup/lunch are not nounset-safe (TOP unbound, run19): relax -u
# run20 preflight: name the missing piece instead of opaque rc127.
[ -d prebuilts/go/linux-x86 ] || { echo "COMPILE-FAIL GO-PREBUILT-MISSING prebuilts/go/linux-x86"; ls prebuilts/go 2>/dev/null || true; exit 1; }
[ -d device/phh/treble ] || { echo "COMPILE-FAIL TREBLE-DEVICE-MISSING device/phh/treble (treble manifest not synced)"; exit 1; }
if ! grep -rqs "lineage_a64_bvN4" device/phh/treble/AndroidProducts.mk device/phh/treble/*.mk 2>/dev/null; then
  if [ -f device/phh/treble/generate.sh ]; then echo "product spec missing, running generate.sh lineage"; (cd device/phh/treble && bash generate.sh lineage) || true; fi
fi
grep -rqs "lineage_a64_bvN4" device/phh/treble/AndroidProducts.mk device/phh/treble/*.mk 2>/dev/null || { echo "COMPILE-FAIL PRODUCT-SPEC-MISSING lineage_a64_bvN4"; ls device/phh/treble/*.mk 2>/dev/null | head -30; exit 1; }
echo "preflight OK go + product lineage_a64_bvN4"
set +u; export TOP="$ROM"
# shellcheck disable=SC1091
source build/envsetup.sh
breakfast "$TARGET" || lunch "$TARGET"
set -u
make -j2 systemimage
IMG=$(bash "$ROOT/verde-gsi/scripts/find-systemimage.sh" "$ROM")
echo "$IMG" > "$LOGS/systemimage-path.txt"
test -s "$IMG"
echo "compile OK systemimage=$IMG"
