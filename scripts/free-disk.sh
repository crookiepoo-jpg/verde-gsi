#!/usr/bin/env bash
set -euo pipefail
df -h /
# Remove preinstalled toolchains this build never uses. Keep Android SDK
# (treble_app build may need ANDROID_HOME) and Java.
sudo rm -rf /usr/share/dotnet /usr/local/.ghcup /opt/ghc \
  /opt/hostedtoolcache/CodeQL /usr/local/share/powershell \
  /usr/local/lib/node_modules 2>/dev/null || true
sudo docker image prune -af 2>/dev/null || true
# Swap for Soong analysis peak on a 16 GB runner.
if [ ! -f /swapfile-verde ]; then
  sudo fallocate -l 16G /swapfile-verde || sudo dd if=/dev/zero of=/swapfile-verde bs=1M count=16384
  sudo chmod 600 /swapfile-verde
  sudo mkswap /swapfile-verde
  sudo swapon /swapfile-verde || true
fi
df -h /
free -h || true
