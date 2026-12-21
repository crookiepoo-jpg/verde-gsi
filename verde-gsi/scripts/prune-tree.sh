#!/bin/bash
# v1.2.0 post-sync slimming: host toolchains for other OSes and test
# data are dead weight on a linux x86_64 runner. Checkout files only;
# never touches kept source needed by soong analysis of systemimage.
set -euo pipefail
source "$(dirname "$0")/common.sh"
cd "$ROM"
before=$(free_gb)
for d in prebuilts/clang/host/darwin-x86 prebuilts/rust/darwin-x86 \
         prebuilts/jdk/jdk21/darwin-x86 prebuilts/jdk/jdk17/darwin-x86 \
         prebuilts/gcc/darwin-x86 prebuilts/ndk-bundle/darwin-x86 \
         external/icu/icu4c/source/test external/icu/icu4j/main/tests \
         prebuilts/clang/host/windows-x86 prebuilts/rust/windows-x86; do
  rm -rf "$d" 2>/dev/null || true
done
find prebuilts -maxdepth 4 -type d \( -name 'darwin-*' -o -name 'windows-*' \) -prune -exec rm -rf {} + 2>/dev/null || true
rm -rf .repo/project-objects 2>/dev/null || true
echo "prune-tree free_gb $before -> $(free_gb)"
