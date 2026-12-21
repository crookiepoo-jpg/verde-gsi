#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/common.sh"
phase_banner "patch + a64 target + prune"
disk_guard patch-start 25
cd "$ROM"
if [ ! -d LineageOS_gsi/patches ]; then
  echo "repo-synced LineageOS_gsi missing, copying pinned outside clone"
  rm -rf LineageOS_gsi; cp -r "$PATCH_SRC" LineageOS_gsi
fi
bash LineageOS_gsi/patches/apply-patches.sh .
# Generate treble lunch targets (lineage_a64_bvN4 etc.)
if [ -f device/phh/treble/generate.sh ]; then
  (cd device/phh/treble && bash generate.sh lineage) || \
  (cd device/phh/treble && bash generate.sh vendor/lineage/config/common_full_phone.mk) || true
fi
grep -r "a64_bvN4" device/phh/treble/*.mk 2>/dev/null | head -3 || echo "WARN a64_bvN4 mk not found yet"
# Free object stores before compile; worktree survives.
rm -rf .repo/project-objects .repo/projects
prune_caches
disk_guard patch-end 20
echo "patch OK free_gb=$(free_gb)"
