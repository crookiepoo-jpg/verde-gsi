#!/usr/bin/env bash
# Free a64 GSI build for verde. Artifact only: no device contact, no flash.
set -euo pipefail
BRANCH="${1:-lineage-23.2}"
PATCH_COMMIT="${2:-7bf212f449d1aa253ebc97b1ab3c4924be88effa}"
TARGET="${TARGET:-lineage_a64_bvN4-bp4a-userdebug}"
ROOT="$PWD"
TREE="$ROOT/rom"
mkdir -p "$ROOT/artifact" "$ROOT/failure"
exec > >(tee "$ROOT/failure/build.log") 2>&1
trap 'tail -n 200 "$ROOT/failure/build.log" > "$ROOT/failure/log-tail.txt" 2>/dev/null || true; df -h / || true' EXIT

echo "== deps =="
sudo apt-get update -qq
sudo apt-get install -y -qq git-core gnupg flex bison build-essential zip curl \
  zlib1g-dev gcc-multilib g++-multilib libc6-dev-i386 libncurses-dev \
  x11proto-core-dev libx11-dev lib32z1-dev libgl1-mesa-dev libxml2-utils \
  xsltproc unzip fontconfig ccache lz4 xz-utils e2fsprogs python3 rsync \
  openjdk-17-jdk-headless > /dev/null
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
mkdir -p "$HOME/bin"
curl -s https://storage.googleapis.com/git-repo-downloads/repo > "$HOME/bin/repo"
chmod +x "$HOME/bin/repo"
export PATH="$HOME/bin:$PATH"
git config --global user.name "verde-gsi-build"
git config --global user.email "verde-gsi-build@localhost"
git config --global color.ui false

echo "== sync $BRANCH (shallow, current-branch only) =="
mkdir -p "$TREE" && cd "$TREE"
repo init -u https://github.com/LineageOS/android.git -b "$BRANCH" \
  --git-lfs --depth=1 --no-clone-bundle
git clone -q https://github.com/MisterZtr/treble_manifest.git \
  .repo/local_manifests -b "$BRANCH"
repo sync -c --force-sync --optimized-fetch --no-tags --no-clone-bundle \
  --prune -j"$(nproc)" || \
repo sync -c --force-sync --optimized-fetch --no-tags --no-clone-bundle \
  --prune -j4
df -h /

echo "== TrebleDroid patches (pinned $PATCH_COMMIT) =="
if [ ! -d LineageOS_gsi ]; then
  git clone -q https://github.com/MisterZtr/LineageOS_gsi.git LineageOS_gsi
fi
git -C LineageOS_gsi fetch -q --depth=1 origin "$PATCH_COMMIT" || true
git -C LineageOS_gsi checkout -q "$PATCH_COMMIT"
bash LineageOS_gsi/patches/apply-patches.sh .

echo "== legacy-kernel BPF fallback check (verde kernel 4.19) =="
if grep -rqiE 'legacy[-_ ]kernel|bpf.*fallback|override.*kernel.*version' \
     device/phh vendor/hardware_overlay treble_app 2>/dev/null; then
  BPF_FALLBACK="present"
else
  BPF_FALLBACK="not-found"
fi
echo "bpf_fallback=$BPF_FALLBACK" | tee "$ROOT/failure/bpf.txt"
echo "NOTE absent fallback = Android 16 QPR2 guest may not boot on 4.19; DSU discard rolls back." \
  >> "${GITHUB_STEP_SUMMARY:-/dev/null}" || true
echo "bpf_fallback=$BPF_FALLBACK" >> "${GITHUB_STEP_SUMMARY:-/dev/null}" || true

echo "== a64 target =="
bash "$ROOT/scripts/add-a64-target.sh" "$TREE"

echo "== treble_app =="
if [ -d treble_app ] && [ -f treble_app/build.sh ]; then
  (cd treble_app && bash build.sh release) || echo "WARN treble_app build failed; continuing with tree copy"
  if [ -f treble_app/TrebleApp.apk ] && [ -d vendor/hardware_overlay/TrebleApp ]; then
    cp treble_app/TrebleApp.apk vendor/hardware_overlay/TrebleApp/app.apk || true
  fi
fi

echo "== compile $TARGET systemimage only =="
export USE_CCACHE=1 CCACHE_COMPRESS=1 CCACHE_MAXSIZE="${CCACHE_MAXSIZE:-8G}"
export CCACHE_DIR="${CCACHE_DIR:-$HOME/ccache}"
mkdir -p "$CCACHE_DIR"
ccache -M "$CCACHE_MAXSIZE" -F 0 || true
# shellcheck disable=SC1091
. build/envsetup.sh
if ! breakfast "$TARGET"; then
  lunch 2>&1 | grep -i a64 > "$ROOT/failure/lunch-a64.txt" || true
  echo "ERROR breakfast $TARGET failed; see failure/lunch-a64.txt" >&2
  exit 1
fi
WITHOUT_CHECK_API=true make systemimage -j"$(nproc)"
ccache -s || true
df -h /

echo "== verify + package =="
bash "$ROOT/scripts/verify-image.sh" "$TREE" "$ROOT/artifact" "$BPF_FALLBACK" "$PATCH_COMMIT" "$BRANCH"
echo "BUILD OK artifact in $ROOT/artifact"
