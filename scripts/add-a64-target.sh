#!/usr/bin/env bash
# Add lineage_a64_bvN4 product target next to MisterZtr's arm64 one.
# a64 = ARM32 userspace + 64-bit binder (verde). bvN4 = A/B vanilla
# no-SU ext4. Idempotent; fails loud if the arm64 template is absent.
set -euo pipefail
TREE="${1:?usage: add-a64-target.sh <source-tree>}"
DEV="$TREE/device/phh/treble"
SRC=""
for cand in "$DEV/lineage_arm64_bvN4.mk" "$DEV/treble_arm64_bvN.mk"; do
  [ -f "$cand" ] && SRC="$cand" && break
done
if [ -z "$SRC" ]; then
  echo "ERROR no arm64 bvN template in $DEV" >&2
  ls "$DEV" >&2 || true
  exit 1
fi
DST="$DEV/lineage_a64_bvN4.mk"
sed -e 's/arm64/a64/g' -e 's/tdgsi_a64_ab/tdgsi_a64_ab/g' "$SRC" > "$DST"
# Ensure ext4 (kernel 4.19: no EROFS) and vanilla identity.
grep -q 'PRODUCT_NAME := lineage_a64_bvN4' "$DST" || \
  sed -i 's/^PRODUCT_NAME :=.*/PRODUCT_NAME := lineage_a64_bvN4/' "$DST"
grep -q 'PRODUCT_DEVICE := tdgsi_a64_ab' "$DST" || \
  sed -i 's/^PRODUCT_DEVICE :=.*/PRODUCT_DEVICE := tdgsi_a64_ab/' "$DST"
if [ -f "$DEV/AndroidProducts.mk" ] && ! grep -q 'lineage_a64_bvN4.mk' "$DEV/AndroidProducts.mk"; then
  printf '\nPRODUCT_MAKEFILES += $(LOCAL_DIR)/lineage_a64_bvN4.mk\n' >> "$DEV/AndroidProducts.mk"
fi
echo "OK a64 target $DST (from $SRC)"
cat "$DST"
