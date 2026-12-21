#!/usr/bin/env bash
# Generate lineage_a64_bvN4 product from the arm64 one (MisterZtr tree
# ships arm64 targets only; device_phh_treble supports a64).
set -euo pipefail
TREE="${1:?usage: add-a64-target.sh <tree>}"
DEV="$TREE/device/phh/treble"
SRC="$DEV/lineage_arm64_bvN4.mk"
DST="$DEV/lineage_a64_bvN4.mk"
if [ ! -f "$SRC" ]; then
  echo "ERROR $SRC missing; cannot generate a64 target" >&2
  ls "$DEV" 2>/dev/null | head -50 || true
  exit 1
fi
if [ ! -f "$DST" ]; then
  sed -e 's/lineage_arm64_bvN4/lineage_a64_bvN4/g' \
      -e 's/tdgsi_arm64_ab/tdgsi_a64_ab/g' \
      -e 's/TARGET_GAPPS_ARCH := arm64/TARGET_GAPPS_ARCH := arm/' \
      "$SRC" > "$DST"
  echo "generated $DST"
fi
grep -q 'lineage_a64_bvN4' "$DST"
# ext4 for kernel 4.19 (EROFS not safe), vanilla no-SU bvN.
if ! grep -q 'BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE' "$DST"; then
  printf '\nBOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := ext4\n' >> "$DST"
fi
AP="$DEV/AndroidProducts.mk"
if [ -f "$AP" ] && ! grep -q 'lineage_a64_bvN4.mk' "$AP"; then
  printf 'PRODUCT_MAKEFILES += $(LOCAL_DIR)/lineage_a64_bvN4.mk\n' >> "$AP"
  echo "registered lineage_a64_bvN4.mk in AndroidProducts.mk"
fi
echo "a64 target OK"
