#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/common.sh"
phase_banner "free-disk"
for d in /usr/share/dotnet /usr/local/lib/android /opt/ghc /opt/hostedtoolcache/CodeQL \
         /usr/local/share/chromium /opt/microsoft /usr/local/lib/node_modules; do
  [ -e "$d" ] && sudo rm -rf "$d" || true
done
sudo docker image prune -af >/dev/null 2>&1 || true
prune_caches
# 2G swapfile if none active (compile memory cap helper, disk-cheap)
if [ "$(free -m | awk '/Swap/{print $2}')" -lt 2048 ] && [ "$(free_gb)" -gt 60 ]; then
  sudo fallocate -l 2G /swapfile-verde 2>/dev/null && sudo chmod 600 /swapfile-verde \
    && sudo mkswap /swapfile-verde >/dev/null && sudo swapon /swapfile-verde || true
fi
df -h "$ROOT"; echo "free-disk OK free_gb=$(free_gb)"
