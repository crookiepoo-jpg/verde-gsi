#!/usr/bin/env bash
# Phase 2: shallow source sync at capped parallelism, retrying narrower.
# v1.0.0 synced at full parallelism inside the monolithic step; the runner died
# ~10 min in with no log artifact. -j2, then -j1 retries, heartbeat on.
source "$(dirname "$0")/common.sh"
export PATH="$HOME/bin:$PATH"
phase_banner "sync $BRANCH"
heartbeat
mkdir -p "$TREE" && cd "$TREE"
if [ ! -d .repo ]; then
  repo init -u https://github.com/LineageOS/android.git -b "$BRANCH" \
    --git-lfs --depth=1 --no-clone-bundle
fi
if [ ! -d .repo/local_manifests ]; then
  git clone -q https://github.com/MisterZtr/treble_manifest.git \
    .repo/local_manifests -b "$BRANCH"
fi
sync_try() {
  repo sync -c --force-sync --optimized-fetch --no-tags --no-clone-bundle \
    --prune --retry-fetches=3 -j"$1"
}
if ! sync_try "$SYNC_JOBS"; then
  echo "WARN sync -j$SYNC_JOBS failed; retry -j1"
  sync_try 1 || { echo "WARN sync retry failed; last try -j1"; sync_try 1; }
fi
echo "sync OK"
df -h /
du -sh "$TREE" 2>/dev/null || true
