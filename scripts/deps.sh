#!/usr/bin/env bash
# Phase 1: build dependencies + repo tool. No source, no compile.
source "$(dirname "$0")/common.sh"
phase_banner deps
sudo apt-get update -qq
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
  git-core gnupg flex bison build-essential zip curl \
  zlib1g-dev gcc-multilib g++-multilib libc6-dev-i386 libncurses-dev \
  x11proto-core-dev libx11-dev lib32z1-dev libgl1-mesa-dev libxml2-utils \
  xsltproc unzip fontconfig ccache lz4 xz-utils e2fsprogs python3 rsync \
  openjdk-17-jdk-headless > /dev/null
# Prune apt immediately: every GB counts for sync (v1.0.2).
prune_runner_caches
mkdir -p "$HOME/bin"
curl -s https://storage.googleapis.com/git-repo-downloads/repo > "$HOME/bin/repo"
chmod +x "$HOME/bin/repo"
git config --global user.name "verde-gsi-build"
git config --global user.email "verde-gsi-build@localhost"
git config --global color.ui false
git config --global core.compression 0
git config --global http.postBuffer 524288000
echo "deps OK"
df -h /
