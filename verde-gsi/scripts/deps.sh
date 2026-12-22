#!/bin/bash
# v1.2.0: no apt in the common path. Runner image ships git/python3/
# JDK/build tools; apt was a slow failure class (run14 died ~22m in,
# before compile). Only repo launcher fetched; tiny apt ONLY if a
# required tool is actually missing.
set -euo pipefail
source "$(dirname "$0")/common.sh"
phase_trap deps
echo "deps v1.2.0 apt-free-common-path"
mkdir -p "$HOME/bin"
if ! command -v repo >/dev/null && [ ! -x "$HOME/bin/repo" ]; then
  for i in 1 2 3; do
    curl -fsSL --retry 3 https://storage.googleapis.com/git-repo-downloads/repo -o "$HOME/bin/repo" && break || sleep 5
  done
  chmod +x "$HOME/bin/repo"
fi
export PATH="$HOME/bin:$PATH"
missing=""
for t in git python3 zip unzip xz bc rsync curl; do
  command -v "$t" >/dev/null || missing="$missing $t"
done
if [ -n "$missing" ]; then
  echo "deps missing:$missing apt-install-small"
  export DEBIAN_FRONTEND=noninteractive
  sudo apt-get -o Acquire::Retries=2 -o Acquire::http::Timeout=30 update
  # shellcheck disable=SC2086
  sudo apt-get install -y --no-install-recommends $missing xz-utils
else
  echo "deps tools-present no-apt"
fi
command -v repo >/dev/null || { echo "DEPS-FAIL repo launcher missing"; exit 1; }
java -version 2>&1 | head -1 || echo "WARN java not on PATH (envsetup may set it)"
echo "deps OK repo=$(command -v repo) free_gb=$(free_gb)"
