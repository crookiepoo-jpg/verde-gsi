#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/common.sh"
phase_banner "verify + package"
IMG="$(cat "$LOGS/systemimage-path.txt" 2>/dev/null || bash "$ROOT/verde-gsi/scripts/find-systemimage.sh" "$ROM")"
test -s "$IMG"
python3 - "$IMG" <<'PY'
import sys
data = open(sys.argv[1], "rb").read(4096)
magic = data[1080:1082]
if magic != b"\x53\xef":
    print(f"VERIFY-FAIL ext4 magic {magic.hex()}"); sys.exit(1)
print("ext4 magic OK")
PY
PROP="$(dirname "$IMG")/system/build.prop"
[ -f "$PROP" ] || PROP="$(find "$ROM/out" -path '*system/build.prop' -print -quit)"
test -n "$PROP" && test -f "$PROP"
ABI="$(grep -m1 '^ro.product.cpu.abi=' "$PROP" | cut -d= -f2 || true)"
PATCH="$(grep -m1 '^ro.build.version.security_patch=' "$PROP" | cut -d= -f2 || true)"
echo "abi=$ABI security_patch=$PATCH"
[ "$ABI" = "armeabi-v7a" ] || { echo "VERIFY-FAIL abi"; exit 1; }
[ "$PATCH" \> "$MIN_SECURITY_PATCH" ] || [ "$PATCH" = "$MIN_SECURITY_PATCH" ] \
  || { echo "VERIFY-FAIL patch $PATCH < $MIN_SECURITY_PATCH"; exit 1; }
mkdir -p "$ARTIFACT"
OUT="$ARTIFACT/verde-lineage-a64-bvN4.img.xz"
xz -T2 -c "$IMG" > "$OUT"
cat > "$ARTIFACT/build-info.txt" <<EOF
target=$LUNCH_TARGET
abi=$ABI
fs=ext4
security_patch=$PATCH
branch=$LINEAGE_BRANCH
image=$(basename "$IMG")
EOF
(cd "$ARTIFACT" && sha256sum "$(basename "$OUT")" build-info.txt > sha256sums.txt \
  && sha256sum -c sha256sums.txt)
test -s "$OUT" && test -s "$ARTIFACT/sha256sums.txt" && test -s "$ARTIFACT/build-info.txt"
ls -lh "$ARTIFACT"
echo "ARTIFACT-READY"
