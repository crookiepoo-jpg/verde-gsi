#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
phase_trap verify
IMG=$(cat "$LOGS/systemimage-path.txt")
mkdir -p "$ROOT/artifact"
# ext4 magic at offset 1080
MAGIC=$(dd if="$IMG" bs=1 skip=1080 count=2 2>/dev/null | od -An -tx1 | tr -d " \n")
[ "$MAGIC" = "53ef" ] || { echo "VERIFY-FAIL ext4 magic=$MAGIC"; exit 1; }
PROP=$(find "$ROM/out" -name build.prop -path "*system*" | head -1 || true)
[ -n "$PROP" ] && [ -f "$PROP" ] || { echo "VERIFY-FAIL build.prop missing"; exit 1; }
ABI=$(grep -m1 "^ro.product.cpu.abi=" "$PROP" | cut -d= -f2)
PATCH=$(grep -m1 "^ro.build.version.security_patch=" "$PROP" | cut -d= -f2)
[ "$ABI" = "armeabi-v7a" ] || { echo "VERIFY-FAIL abi=$ABI"; exit 1; }
[ ! "$PATCH" \< "$MIN_PATCH" ] || { echo "VERIFY-FAIL patch=$PATCH min=$MIN_PATCH"; exit 1; }
xz -T2 -c "$IMG" > "$ROOT/artifact/verde-a64-system.img.xz"
printf "target=%s\nabi=%s\npatch=%s\nimage=%s\n" "$TARGET" "$ABI" "$PATCH" "$(basename "$IMG")" > "$ROOT/artifact/build-info.txt"
(cd "$ROOT/artifact" && sha256sum verde-a64-system.img.xz build-info.txt > sha256sums.txt && sha256sum -c sha256sums.txt)
echo ARTIFACT-READY
