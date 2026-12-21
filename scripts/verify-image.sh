#!/usr/bin/env bash
# Phase 5: find system.img, verify (ext4, a64 ABI, patch gate), package xz.
# v1.0.3: robust find (any depth under out/, obj/ excluded, recorded
# PRODUCT_OUT honoured) and hard artifact assertion at the end.
# Missing image or missing artifact files = exit 1, never green-empty.
set -euo pipefail
TREE="${1:?usage: verify-image.sh <tree> <artifact-dir> [bpf] [patch-commit] [branch]}"
ART="${2:?artifact dir}"
BPF="${3:-unknown}"
PATCH_COMMIT="${4:-unknown}"
BRANCH="${5:-lineage-23.2}"
STOCK_PATCH="${STOCK_PATCH:-2026-09-05}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$ART"

if ! IMG="$(bash "$SCRIPT_DIR/find-systemimage.sh" "$TREE")"; then
  echo "ERROR NO-SYSTEMIMAGE verify cannot package; failing job" >&2
  exit 1
fi
echo "image $IMG"
ls -lh "$IMG"
# ext4 magic 0xEF53 little-endian at offset 1080 -> bytes 53 ef
MAGIC="$(dd if="$IMG" bs=1 skip=1080 count=2 2>/dev/null | od -An -tx1 | tr -d ' \n')"
echo "ext4 magic=$MAGIC"
if [ "$MAGIC" != "53ef" ]; then
  echo "ERROR not ext4 (magic $MAGIC); EROFS/other refused for kernel 4.19" >&2
  exit 1
fi
# build.prop: beside the image first, then anywhere under product out.
PROP=""
for cand in "$(dirname "$IMG")/system/build.prop" \
            "$(dirname "$IMG")/build.prop"; do
  if [ -f "$cand" ]; then PROP="$cand"; break; fi
done
if [ -z "$PROP" ]; then
  PROP="$(find "$TREE/out/target/product" -path '*/system/build.prop' \
            2>/dev/null | head -1 || true)"
fi
ABI=""; PATCH=""
if [ -n "$PROP" ] && [ -f "$PROP" ]; then
  echo "build.prop $PROP"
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
# Hard assertion: artifact must exist, be non-empty, and hash-verify.
for f in "$OUT" "$ART/sha256sums.txt" "$ART/build-info.json"; do
  if [ ! -s "$f" ]; then
    echo "ERROR ARTIFACT-MISSING $f missing or empty; failing job" >&2
    ls -la "$ART" >&2 || true
    exit 1
  fi
done
(cd "$ART" && sha256sum -c sha256sums.txt)
ls -lh "$ART"
echo "verify OK"
echo "ARTIFACT-READY $OUT sha256=$SHA"
