#!/usr/bin/env bash
# Phase 2: minimal + chunked source sync (v1.0.4 disk fix).
# v1.0.3 sync filled the runner: rom/ 117G, free_gb=1, even with
# partial/shallow clone (checkout fetches every blob <=10M and
# .repo objects duplicate the worktree). Now:
#  1. minimal-manifest.py removes kernel/device/vendor/emulator/
#     test/cts/huge-prebuilt projects a GSI never builds, generated
#     from the resolved manifest (no stale hardcoded names).
#  2. sync-chunked.py syncs in batches, pruning each batch's .repo
#     git objects (patch-target projects keep theirs for git am),
#     disk guard prunes <30G free and stops cleanly <18G free --
#     long before the runner dies at 1G.
source "$(dirname "$0")/common.sh"
export PATH="$HOME/bin:$PATH"
export GIT_LFS_SKIP_SMUDGE=1
phase_banner "sync $BRANCH minimal+chunked"
disk_guard 55 sync-start
mkdir -p "$TREE" && cd "$TREE"
if [ ! -d .repo ]; then
  repo init -u https://github.com/LineageOS/android.git -b "$BRANCH" \
    --depth=1 --partial-clone --clone-filter=blob:none \
    --no-clone-bundle -g default,-darwin,-mips,-notdefault
fi
if [ ! -d .repo/local_manifests ]; then
  git clone -q --depth=1 https://github.com/MisterZtr/treble_manifest.git \
    .repo/local_manifests -b "$BRANCH"
fi
# v1.0.6: do NOT pre-clone LineageOS_gsi into rom/. treble_manifest
# lists it as a repo project, so repo sync owns rom/LineageOS_gsi;
# the v1.0.4/v1.0.5 manual pre-clone (real .git dir) collided with
# repo's gitfile checkout: batch 1/26 "unsupported checkout state".
# Heal a stale pre-clone from those versions, then clone the pinned
# patches OUTSIDE rom/ ($PATCH_SRC) purely so sync-chunked knows
# which projects must keep git objects for `git am`.
if [ -d LineageOS_gsi/.git ]; then
  echo "removing stale manual LineageOS_gsi pre-clone; repo sync owns it"
  rm -rf LineageOS_gsi
fi
ensure_patch_src
echo "patches pre-clone (outside rom): $PATCH_SRC"

python3 "$ROOT/scripts/minimal-manifest.py" "$TREE" \
  "$ROOT/logs/minimal-manifest.txt"
cp "$ROOT/logs/minimal-manifest.txt" "$ROOT/failure/" 2>/dev/null || true
head -1 "$ROOT/logs/minimal-manifest.txt"

python3 "$ROOT/scripts/sync-chunked.py" "$ROOT"
echo "sync OK"
df -h /
du -sh "$TREE" 2>/dev/null || true
disk_guard 25 sync-end
