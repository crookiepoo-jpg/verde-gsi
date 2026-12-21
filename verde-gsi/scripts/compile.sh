#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
cd "$ROM"; disk_guard compile-start 18
export USE_CCACHE=1 CCACHE_DIR="$HOME/.ccache" CCACHE_MAXSIZE=2G
# shellcheck disable=SC1091
source build/envsetup.sh
lunch "$TARGET" || breakfast a64_bvN || lunch lineage_a64_bvN-userdebug
make -j2 systemimage
IMG=$(bash "$ROOT/verde-gsi/scripts/find-systemimage.sh" "$ROM")
echo "$IMG" > "$LOGS/systemimage-path.txt"
test -s "$IMG"
echo "compile OK systemimage=$IMG"
