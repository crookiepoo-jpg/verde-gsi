#!/usr/bin/env bash
# Phase 1: build dependencies + repo tool.
source "$(dirname "$0")/common.sh"
phase_banner "deps"
export DEBIAN_FRONTEND=noninteractive
sudo apt-get update -qq
sudo apt-get install -y -qq \
  bc bison build-essential ccache curl flex g++-multilib gcc-multilib \
  git git-lfs gnupg gperf imagemagick lib32ncurses-dev lib32readline-dev \
  lib32z1-dev liblz4-tool libncurses-dev libsdl1.2-dev libssl-dev \
  libxml2 libxml2-utils lzop openjdk-17-jdk pngcrush python3 rsync \
  schedtool squashfs-tools xsltproc xz-utils zip zlib1g-dev >/dev/null
mkdir -p "$HOME/bin"
if [ ! -x "$HOME/bin/repo" ]; then
  curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo \
    -o "$HOME/bin/repo"
  chmod +x "$HOME/bin/repo"
fi
git config --global user.email "verde-gsi-build@localhost"
git config --global user.name "verde-gsi-build"
git config --global color.ui false
java -version 2>&1 | head -1 || true
"$HOME/bin/repo" --version 2>&1 | head -2 || true
prune_runner_caches
echo "deps OK"
disk_guard 45 deps-end
