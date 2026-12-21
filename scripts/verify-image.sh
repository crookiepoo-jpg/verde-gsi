#!/usr/bin/env bash
# Phase 5: verify system.img (ext4, a64 ABI, patch gate), package xz.
set -euo pipefail
TREE="${1:?usage: verify-image.sh <tree> <artifact-dir> [bpf] [patch-commit] [branch]}"
ART="${2:?artifact dir}"
BPF="${3:-unknown}"
PATCH_COMMIT="${4:-unknown}"
BRANCH="${5:-lineage-23.2}"
STOCK_PATCH="${STOCK_PATCH:-2026-09-05}"
mkdir -p "$ART"
IMG="$(find "$TREE/out/target/product" -maxdepth 2 -name system.img 2>/dev/null | head -1)"
if [ -z "$IMG" ]; then
  echo "ERROR system.img not found under $TREE/out" >&2
  exit 1
fi
echo "image $IMG"
# ext4 magic 0xEF53 little-endian at offset 1080 -> bytes 53 ef
MAGIC="$(dd if="$IMG" bs=1 skip=1080 count=2 2>/dev/null | od -An -tx1 | tr -d ' \n')"
echo "ext4 magic=$MAGIC"
if [ "$MAGIC" != "53ef" ]; then
  echo "ERROR not ext4 (magic $MAGIC); EROFS/other refused for kernel 4.19" >&2
  exit 1
fi
PROP="$(find "$TREE/out/target/product" -maxdepth 3 -path '*/system/build.prop' 2>/dev/null | head -1)"
ABI=""; PATCH=""
if [ -n "$PROP" ]; then
  ABI="$(grep -m1 '^ro.product.cpu.abilist=' "$PROP" | cut -d= -f2 || true)"
  PATCH="$(grep -m1 '^ro.build.version.security_patch=' "$PROP" | cut -d= -f2 || true)"
fi
echo "abi=$ABI security_patch=$PATCH stock=$STOCK_PATCH"
case "$ABI" in
  *armeabi-v7a*) : ;;
  *) echo "ERROR ABI $ABI is not a64 (armeabi-v7a expected)" >&2; exit 1 ;;
esac
if [ -z "$PATCH" ] || [ "$PATCH" \< "$STOCK_PATCH" ]; then
  echo "ERROR guest security_patch $PATCH < stock $STOCK_PATCH; DSU rollback would refuse" >&2
  exit 1
fi
OUT="$ART/lineage-23.2-verde-a64_bvN4-ext4.img.xz"
xz -T2 -c "$IMG" > "$OUT"
SHA="$(sha256sum "$OUT" | awk '{print $1}')"
echo "$SHA  $(basename "$OUT")" > "$ART/sha256sums.txt"
cat > "$ART/build-info.json" <<JSON
{
  "target": "lineage_a64_bvN4-bp4a-userdebug",
  "arch": "a64",
  "filesystem": "ext4",
  "security_patch": "$PATCH",
  "stock_patch": "$STOCK_PATCH",
  "branch": "$BRANCH",
  "patch_commit": "$PATCH_COMMIT",
  "bpf_fallback": "$BPF",
  "image": "$(basename "$OUT")",
  "image_sha256": "$SHA"
}
JSON
ls -lh "$ART"
echo "verify OK"
