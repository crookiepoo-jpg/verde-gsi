#!/usr/bin/env bash
# Phase 0: reclaim runner disk, small swap (v1.0.2 disk fix).
source "$(dirname "$0")/common.sh"
phase_banner "free-disk"
sudo rm -rf /opt/hostedtoolcache /usr/local/lib/android /usr/share/dotnet \
  /opt/ghc /usr/local/.ghcup /usr/share/swift /opt/google/chrome \
  /usr/lib/firefox /usr/local/share/boost /opt/az 2>/dev/null || true
rm -rf "$HOME/.gradle" "$HOME/.m2" "$HOME/.cache" 2>/dev/null || true
sudo docker image prune -af 2>/dev/null || true
prune_runner_caches
# 4G swap only; a 12G swapfile eats disk the sync needs.
if [ ! -f /swapfile-verde ]; then
  sudo fallocate -l 4G /swapfile-verde 2>/dev/null \
    && sudo chmod 600 /swapfile-verde \
    && sudo mkswap /swapfile-verde >/dev/null 2>&1 \
    && sudo swapon /swapfile-verde 2>/dev/null \
    || echo "WARN swap setup skipped"
fi
df -h /
echo "free-disk OK free_gb=$(disk_free_gb)"
