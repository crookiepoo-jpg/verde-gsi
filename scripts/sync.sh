#!/usr/bin/env bash
# Phase 2: partial + shallow source sync, disk-guarded.
# v1.0.1 filled the runner disk during sync (No space left on device).
# v1.0.2: partial clone (large blobs lazy-fetched only if the build
# touches them), depth=1, no LFS smudge, no darwin group, ccache not
# restored yet, watchdog prunes caches and stops sync cleanly before
# the disk hits zero so logs still upload.
source "$(dirname "$0")/common.sh"
export PATH="$HOME/bin:$PATH"
export GIT_LFS_SKIP_SMUDGE=1
phase_banner "sync $BRANCH"
disk_guard 45 sync-start
heartbeat
mkdir -p "$TREE" && cd "$TREE"
if [ ! -d .repo ]; then
  repo init -u https://github.com/LineageOS/android.git -b "$BRANCH" \
    --depth=1 --partial-clone --clone-filter=blob:limit=10M \
    --no-clone-bundle -g default,-darwin
fi
if [ ! -d .repo/local_manifests ]; then
  git clone -q --depth=1 https://github.com/MisterZtr/treble_manifest.git \
    .repo/local_manifests -b "$BRANCH"
fi

sync_try() {
  # Monitored sync: prune caches when disk gets low; stop cleanly
  # (DISK-GUARD-FAIL + logs) rather than filling the runner to zero.
  repo sync -c --force-sync --optimized-fetch --no-tags --no-clone-bundle \
    --prune --retry-fetches=3 -j"$1" &
  local pid=$! free
  while kill -0 "$pid" 2>/dev/null; do
    sleep 30
    free="$(disk_free_gb)"
    if [ "${free:-99}" -lt 8 ]; then
      echo "disk-watch free_gb=$free pruning caches"
      prune_runner_caches
      free="$(disk_free_gb)"
    fi
    if [ "${free:-99}" -lt 3 ]; then
      echo "DISK-GUARD-FAIL phase=sync free_gb=$free stopping sync cleanly" \
        | tee "$ROOT/failure/disk-guard.txt"
      kill "$pid" 2>/dev/null || true
      sleep 5
      kill -9 "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
      return 97
    fi
  done
  wait "$pid"
}

rc=0
sync_try "$SYNC_JOBS" || rc=$?
if [ "$rc" = 97 ]; then
  echo "sync stopped by disk guard; see failure/disk-guard.txt" >&2
  df -h /; du -sh "$TREE" 2>/dev/null || true
  exit 97
fi
if [ "$rc" != 0 ]; then
  echo "WARN sync -j$SYNC_JOBS failed rc=$rc; retry -j1"
  disk_guard 10 sync-retry
  sync_try 1 || { echo "WARN sync retry failed; last try -j1"; sync_try 1; }
fi
echo "sync OK"
df -h /
du -sh "$TREE" 2>/dev/null || true
disk_guard 12 sync-end
