#!/usr/bin/env bash
# Verify built system.img: ext4, a64 props, patch >= stock, then xz + hash.
set -euo pipefail
TREE="${1:?tree}"; OUT="${2:?artifact dir}"; BPF="${3:-unknown}"
PATCH_COMMIT="${4:-unknown}"; BRANCH="${5:-lineage-23.2}"
STOCK_PATCH="${STOCK_PATCH:-2026-09-05}"
IMG="$(find "$TREE/out/target/product" -maxdepth 2 -name system.img | head -1)"
[ -n "$IMG" ] && [ -f "$IMG" ] || { echo "ERROR system.img not found" >&2; exit 1; }
mkdir -p "$OUT"
file "$IMG"
# ext4 magic at offset 1080: 53 EF
MAGIC="$(dd if="$IMG" bs=1 skip=1080 count=2 2>/dev/null | od -An -tx1 | tr -d ' \n')"
[ "$MAGIC" = "53ef" ] || { echo "ERROR not ext4 (magic=$MAGIC); verde 4.19 needs ext4" >&2; exit 1; }
PROPS="$(debugfs -R 'cat /system/build.prop' "$IMG" 2>/dev/null || \
         debugfs -R 'cat /build.prop' "$IMG" 2>/dev/null || true)"
getprop() { printf '%s\n' "$PROPS" | grep -m1 "^$1=" | cut -d= -f2- || true; }
PATCH="$(getprop ro.build.version.security_patch)"
ABI="$(getprop ro.product.cpu.abi)"
SDK="$(getprop ro.build.version.sdk)"
echo "props abi=$ABI sdk=$SDK security_patch=$PATCH"
case "$ABI" in
  armeabi-v7a|armeabi) ;;
  *) echo "ERROR abi=$ABI is not a64 userspace" >&2; exit 1 ;;
esac
if [ -z "$PATCH" ] || [ "$PATCH" \< "$STOCK_PATCH" ]; then
  echo "ERROR security_patch=$PATCH < stock $STOCK_PATCH (DSU rollback gate)" >&2
  exit 1
fi
NAME="lineage-23.2-verde-a64_bvN4-ext4.img.xz"
xz -T2 -6 -c "$IMG" > "$OUT/$NAME"
SHA="$(sha256sum "$OUT/$NAME" | cut -d' ' -f1)"
printf '%s  %s\n' "$SHA" "$NAME" > "$OUT/SHA256SUMS.txt"
cat > "$OUT/build-info.json" <<EOF
{
  "target": "lineage_a64_bvN4-bp4a-userdebug",
  "arch": "a64",
  "filesystem": "ext4",
  "variant": "bvN4 vanilla no-su",
  "branch": "$BRANCH",
  "patch_commit": "$PATCH_COMMIT",
  "security_patch": "$PATCH",
  "sdk": "$SDK",
  "abi": "$ABI",
  "bpf_fallback": "$BPF",
  "image": "$NAME",
  "image_sha256": "$SHA",
  "signed": false,
  "flash": "none - DSU guest only via verde-lineage gates"
}
EOF
ls -lh "$OUT"
echo "VERIFY OK patch=$PATCH sha256=$SHA"
