#!/bin/bash
set -euo pipefail
echo "deps trimmed apt retries=2 timeout=45"
if command -v repo >/dev/null && command -v git >/dev/null && command -v python3 >/dev/null; then echo "apt skipped tools-present"; exit 0; fi
export DEBIAN_FRONTEND=noninteractive
for i in 1 2; do sudo apt-get -o Acquire::Retries=2 -o Acquire::http::Timeout=30 update && break || sleep 10; done
sudo apt-get install -y --no-install-recommends git curl python3 zip unzip xz-utils bc bison build-essential flex gperf libssl-dev libncurses-dev lz4 pngcrush rsync schedtool squashfs-tools xsltproc zlib1g-dev openjdk-17-jdk-headless ccache
mkdir -p ~/bin; curl -s https://storage.googleapis.com/git-repo-downloads/repo > ~/bin/repo; chmod +x ~/bin/repo
echo "$HOME/bin" >> "$GITHUB_PATH"
