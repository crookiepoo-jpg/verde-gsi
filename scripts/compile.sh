#!/usr/bin/env bash
# Phase 4: compile systemimage only, capped jobs/memory, disk-guarded.
source "$(dirname "$0")/common.sh"
phase_banner "compile $TARGET"
disk_guard 20 compile-start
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
WITHOUT_CHECK_API=true make systemimage -j"$JOBS"
ccache -s || true
echo "compile OK"
df -h /
