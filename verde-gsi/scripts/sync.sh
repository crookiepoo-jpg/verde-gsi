#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/common.sh"
export PATH="$HOME/bin:$PATH" GIT_LFS_SKIP_SMUDGE=1
phase_banner "sync ${LINEAGE_BRANCH} minimal+chunked"
disk_guard sync-start 55
mkdir -p "$ROM"; cd "$ROM"
if [ ! -d .repo ]; then
  repo init -u "$MANIFEST_URL" -b "$LINEAGE_BRANCH" --depth=1 --partial-clone \
    --clone-filter=blob:none --no-clone-bundle -g default,-darwin,-mips,-notdefault
fi
if [ ! -d .repo/local_manifests/.git ]; then
  rm -rf .repo/local_manifests
  git clone --depth=1 -b "$LINEAGE_BRANCH" "$TREBLE_MANIFEST_URL" .repo/local_manifests \
    || git clone --depth=1 "$TREBLE_MANIFEST_URL" .repo/local_manifests
fi
# Patches cloned OUTSIDE rom/ — repo sync owns rom/LineageOS_gsi.
if [ ! -d "$PATCH_SRC/.git" ]; then
  rm -rf "$PATCH_SRC"
  git clone --depth=1 -b "$LINEAGE_BRANCH" "$PATCHES_URL" "$PATCH_SRC" \
    || git clone --depth=1 "$PATCHES_URL" "$PATCH_SRC"
fi
echo "patches pre-clone (outside rom): $PATCH_SRC"
# Heal stale manual pre-clone that breaks repo checkout.
if [ -d "$ROM/LineageOS_gsi/.git" ]; then rm -rf "$ROM/LineageOS_gsi"; fi
python3 "$ROOT/verde-gsi/scripts/minimal-manifest.py" "$ROM" "$LOGS"
python3 "$ROOT/verde-gsi/scripts/sync-chunked.py" "$ROM" "$LOGS"
disk_guard sync-end 18
echo "sync OK free_gb=$(free_gb)"
