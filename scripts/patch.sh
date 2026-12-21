#!/usr/bin/env bash
# Phase 3: TrebleDroid patches (pinned), BPF fallback check, a64 target,
# treble_app, then prune git metadata before compile.
source "$(dirname "$0")/common.sh"
phase_banner "patch $PATCH_COMMIT"
disk_guard 25 patch-start
cd "$TREE"
# rom/LineageOS_gsi is a repo-synced project (treble_manifest);
# v1.0.6 keeps its git objects through chunked sync so the pinned
# commit can be checked out here, exactly like upstream's flow.
if [ -e LineageOS_gsi/.git ]; then
  git -C LineageOS_gsi fetch -q --depth=1 origin "$PATCH_COMMIT" || true
  git -C LineageOS_gsi checkout -q "$PATCH_COMMIT"
else
  # Sync did not deliver it (manifest change?): fall back to the
  # pinned outside clone. No repo sync runs after this phase, so
  # materialising it in the tree now cannot collide with anything.
  echo "WARN rom/LineageOS_gsi missing after sync; using $PATCH_SRC"
  ensure_patch_src
  rm -rf LineageOS_gsi
  cp -a "$PATCH_SRC" LineageOS_gsi
fi
bash LineageOS_gsi/patches/apply-patches.sh .

echo "== legacy-kernel BPF fallback check (verde kernel 4.19) =="
if grep -rqiE 'legacy[-_ ]kernel|bpf.*fallback|override.*kernel.*version' \
     device/phh vendor/hardware_overlay treble_app 2>/dev/null; then
  BPF_FALLBACK="present"
else
  BPF_FALLBACK="not-found"
fi
echo "bpf_fallback=$BPF_FALLBACK" | tee "$ROOT/logs/bpf.txt" "$ROOT/failure/bpf.txt"
echo "NOTE absent fallback = Android 16 QPR2 guest may not boot on 4.19; DSU discard rolls back." \
  >> "${GITHUB_STEP_SUMMARY:-/dev/null}" || true
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "BPF_FALLBACK=$BPF_FALLBACK" >> "$GITHUB_ENV"
fi

echo "== a64 target =="
bash "$ROOT/scripts/add-a64-target.sh" "$TREE"

echo "== treble_app =="
if [ -d treble_app ] && [ -f treble_app/build.sh ]; then
  (cd treble_app && bash build.sh release) || echo "WARN treble_app build failed; continuing with tree copy"
  if [ -f treble_app/TrebleApp.apk ] && [ -d vendor/hardware_overlay/TrebleApp ]; then
    cp treble_app/TrebleApp.apk vendor/hardware_overlay/TrebleApp/app.apk || true
  fi
fi

echo "== prune git metadata before compile =="
du -sh .repo 2>/dev/null || true
rm -rf .repo LineageOS_gsi/.git
find . -maxdepth 4 -name .git -type f -delete 2>/dev/null || true
prune_runner_caches
df -h /
echo "patch OK"
disk_guard 30 patch-end
