#!/usr/bin/env bash
# Phase 4: compile systemimage only, capped jobs/memory, disk-guarded.
# v1.0.3: after make, FIND the system image and fail if it is missing.
# A compile step that "succeeds" with no system.img is a failure.
source "$(dirname "$0")/common.sh"
phase_banner "compile $TARGET"
disk_guard 30 compile-start
heartbeat
cd "$TREE"
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export _JAVA_OPTIONS="-Xmx4096m"
export GOMEMLIMIT="${GOMEMLIMIT:-6GiB}"
export USE_CCACHE=1 CCACHE_COMPRESS=1 CCACHE_MAXSIZE="${CCACHE_MAXSIZE:-2G}"
export CCACHE_DIR="${CCACHE_DIR:-$HOME/ccache}"
mkdir -p "$CCACHE_DIR"
ccache -M "$CCACHE_MAXSIZE" -F 0 || true
# shellcheck disable=SC1091
. build/envsetup.sh
if ! breakfast "$TARGET"; then
  lunch 2>&1 | grep -i a64 > "$ROOT/logs/lunch-a64.txt" || true
  cp "$ROOT/logs/lunch-a64.txt" "$ROOT/failure/lunch-a64.txt" 2>/dev/null || true
  echo "ERROR breakfast $TARGET failed; see logs/lunch-a64.txt" >&2
  exit 1
fi
# Record where the build says its product output lives, for verify phase.
PRODUCT_OUT="${ANDROID_PRODUCT_OUT:-}"
if [ -z "$PRODUCT_OUT" ] && command -v get_build_var >/dev/null 2>&1; then
  PRODUCT_OUT="$(get_build_var PRODUCT_OUT 2>/dev/null || true)"
fi
echo "PRODUCT_OUT=${PRODUCT_OUT:-unknown} TARGET_DEVICE=${TARGET_DEVICE:-unknown}"
if [ -n "$PRODUCT_OUT" ]; then
  printf '%s\n' "$PRODUCT_OUT" > "$ROOT/logs/product-out.txt"
fi
WITHOUT_CHECK_API=true make systemimage -j"$JOBS"
ccache -s || true
echo "== locate systemimage =="
if ! IMG="$(bash "$ROOT/scripts/find-systemimage.sh" "$TREE" "$PRODUCT_OUT" \
      2> "$ROOT/logs/find-systemimage.log")"; then
  cat "$ROOT/logs/find-systemimage.log" >&2 || true
  cp "$ROOT/logs/find-systemimage.log" "$ROOT/failure/no-systemimage.txt" 2>/dev/null || true
  echo "ERROR NO-SYSTEMIMAGE make finished but no system.img found; failing job" >&2
  exit 1
fi
cat "$ROOT/logs/find-systemimage.log" || true
printf '%s\n' "$IMG" > "$ROOT/logs/systemimage-path.txt"
ls -lh "$IMG"
echo "compile OK systemimage=$IMG"
df -h /
