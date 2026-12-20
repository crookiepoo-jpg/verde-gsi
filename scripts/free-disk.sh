#!/usr/bin/env bash
set -euo pipefail
df -h /
# Remove preinstalled toolchains this build never uses. Keep Android SDK
# (treble_app build may need ANDROID_HOME) and Java.
sudo rm -rf /usr/share/dotnet /usr/local/.ghcup /opt/ghc \
  /opt/hostedtoolcache/CodeQL /usr/local/share/powershell \
  /usr/local/lib/node_modules /usr/share/swift /opt/microsoft \
  /usr/local/share/boost /opt/az /usr/lib/google-cloud-sdk 2>/dev/null || true
sudo docker image prune -af 2>/dev/null || true
# Swap for Soong analysis peak on a 16 GB runner. 12G (v1.0.1):
# v1.0.0 runner died mid-step; keep more disk headroom for sync+out.
if [ ! -f /swapfile-verde ]; then
  sudo fallocate -l 12G /swapfile-verde || sudo dd if=/dev/zero of=/swapfile-verde bs=1M count=12288
  sudo chmod 600 /swapfile-verde
  sudo mkswap /swapfile-verde
  sudo swapon /swapfile-verde || true
fi
df -h /
free -h || true
sudo apt-get clean 2>/dev/null || true
df -h /
