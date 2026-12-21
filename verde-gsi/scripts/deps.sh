#!/usr/bin/env bash
# Trimmed deps: skip apt if tools present, 2 update attempts, retries=2.
set -euo pipefail
. "$(dirname "$0")/common.sh"
phase_banner "deps trimmed apt retries=2 timeout=45"
export DEBIAN_FRONTEND=noninteractive
need=0
for c in git python3 make gcc g++ bc bison flex zip unzip curl xz ccache; do
  command -v "$c" >/dev/null 2>&1 || need=1
done
if [ "$need" -eq 1 ]; then
  APT_OPTS=(-o Acquire::Retries=2 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30)
  ok=0
  for attempt in 1 2; do
    echo "apt update attempt $attempt/2"
    if timeout 600 sudo apt-get "${APT_OPTS[@]}" update -qq; then ok=1; break; fi
    sleep 10
  done
  [ "$ok" -eq 1 ] || { echo "DEPS-FAIL apt update"; exit 1; }
  timeout 2400 sudo apt-get "${APT_OPTS[@]}" install -y -qq --no-install-recommends \
    bc bison build-essential ccache curl flex g++-multilib gcc-multilib \
    git git-lfs gnupg gperf imagemagick lib32z1-dev liblz4-tool \
    libncurses-dev libsdl1.2-dev libssl-dev libxml2 libxml2-utils lzop \
    pngcrush python3 rsync schedtool squashfs-tools unzip xsltproc \
    xz-utils zip zlib1g-dev
else
  echo "deps present, apt skipped"
fi
if ! command -v repo >/dev/null 2>&1; then
  mkdir -p "$HOME/bin"
  curl -fsSL --retry 3 --retry-delay 5 https://storage.googleapis.com/git-repo-downloads/repo -o "$HOME/bin/repo"
  chmod +x "$HOME/bin/repo"
fi
export PATH="$HOME/bin:$PATH"
git config --global user.email "verde-gsi@localhost"
git config --global user.name "verde-gsi-build"
git config --global color.ui false
repo --version | head -2 || true
echo "deps OK free_gb=$(free_gb)"
