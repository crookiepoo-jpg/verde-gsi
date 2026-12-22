#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
phase_trap sync
export PATH="$HOME/bin:$PATH"
echo "== phase: sync $LINEAGE_BRANCH minimal+chunked jobs=$SYNC_JOBS batch=$SYNC_BATCH timeout=170m =="
disk_guard sync-start 55
git config --global user.email "gsi@localhost"; git config --global user.name "verde-gsi"
# run18: lowSpeedLimit 1000/120 aborted huge clang promisor fetch (curl 28
# too-slow) at free120G. Never abort slow-but-alive fetches; HTTP/1.1 avoids
# HTTP/2 stall on giant packfiles; chunked retries handle true transients.
git config --global http.lowSpeedLimit 0; git config --global http.lowSpeedTime 0
git config --global http.version HTTP/1.1; git config --global http.postBuffer 524288000
ensure_patch_src
mkdir -p "$ROM"; cd "$ROM"
# Stale manual pre-clone where repo sync owns the path breaks checkout.
if [ -d LineageOS_gsi/.git ]; then rm -rf LineageOS_gsi; fi
if [ ! -d .repo ]; then
 repo init -u https://github.com/LineageOS/android.git -b "$LINEAGE_BRANCH" --depth=1 --partial-clone --clone-filter=blob:none --no-clone-bundle -g default,darwin,windows,mips,notdefault,platform-darwin,platform-windows,platform-linux
fi
mkdir -p .repo/local_manifests
# run21/22: init disabled darwin/notdefault groups, then explicit sync of a
# kept linux host project sharing a repo name with its darwin twin died
# 'project group must be enabled for prebuilts/clang/host/darwin-x86' unit9/133.
# Enable all groups at init; minimal-manifest removes disabled-host projects
# and sync-chunked only ever explicit-syncs the kept list, so nothing extra
# is fetched. Group enablement only removes the repo group gate.
# run20: treble manifest URL was main/lineage-23.2.xml + main/default.xml
# (both 404, swallowed by ||true) so device/phh/treble never synced and
# lunch died "no product spec for lineage_a64_bvN4". Real file is
# manifest.xml on branch lineage-23.2. Always refresh, hard-fail.
curl -fsSL --retry 3 https://raw.githubusercontent.com/MisterZtr/treble_manifest/lineage-23.2/manifest.xml -o .repo/local_manifests/treble.xml
grep -q 'path="device/phh/treble"' .repo/local_manifests/treble.xml || { echo "SYNC-FAIL treble-manifest missing device/phh/treble"; exit 1; }
# run24: treble manifest pins TrebleDroid/treble_app revision=master, but
# upstream renamed default branch master->main (master 404, verified
# 2026-12-22); sync died "couldn't find remote ref refs/heads/master"
# treble_app only, free61G. Rewrite that one project revision; other
# master projects (vndk-tests/lptools/QcRilAm/vndk-v28) verified alive.
sed -i '/name="TrebleDroid\/treble_app"/s/revision="master"/revision="main"/' .repo/local_manifests/treble.xml
grep -q 'name="TrebleDroid/treble_app"[^>]*revision="main"' .repo/local_manifests/treble.xml || { echo "SYNC-FAIL treble_app revision not main"; exit 1; }
echo "treble_app revision=main OK"
echo "treble-manifest OK device/phh/treble present"
python3 "$ROOT/verde-gsi/scripts/minimal-manifest.py" "$ROM" "$LOGS/minimal-manifest.txt" "$LOGS/kept-projects.txt"
# run25 defense-in-depth: zz extend-project must pin treble_app main even
# if treble.xml rewrite was lost to a stale ship revert.
grep -q '<extend-project name="TrebleDroid/treble_app" revision="main"/>' .repo/local_manifests/zz-verde-minimal.xml || { echo "SYNC-FAIL treble_app extend-project main missing"; exit 1; }
echo "treble_app extend-project revision=main OK"
python3 "$ROOT/verde-gsi/scripts/sync-chunked.py" "$ROM" "$LOGS/kept-projects.txt"
disk_guard sync-done 18
echo "sync OK free_gb=$(free_gb)"
