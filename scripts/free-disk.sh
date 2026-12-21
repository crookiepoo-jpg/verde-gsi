#!/usr/bin/env bash
set -euo pipefail
df -h /
# v1.0.2 aggressive reclaim: v1.0.1 sync filled the disk. Remove every
# preinstalled toolchain this build never uses, Android SDK included
# (treble_app build is best-effort/warn-continue; the tree ships a
# prebuilt TrebleApp overlay). Keep /usr/lib/jvm (Java 17 for Soong).
sudo rm -rf /usr/share/dotnet /usr/local/.ghcup /opt/ghc \
  /opt/hostedtoolcache /usr/local/share/powershell \
  /usr/local/lib/node_modules /usr/share/swift /opt/microsoft \
  /usr/local/share/boost /opt/az /usr/lib/google-cloud-sdk \
  /usr/local/lib/android /opt/android-sdk \
  /usr/local/share/chromium /usr/share/chromium \
  /opt/google/chrome /usr/lib/firefox /usr/share/firefox \
  /usr/local/julia* /opt/mssql-tools* /usr/share/gradle* \
  /usr/local/lib/gradle* /opt/gradle* /usr/share/maven* \
  /usr/local/share/vcpkg /opt/vcpkg 2>/dev/null || true
sudo docker image prune -af 2>/dev/null || true
sudo apt-get clean 2>/dev/null || true
sudo rm -rf /var/lib/apt/lists/* 2>/dev/null || true
# Swap 4G only (was 12G): disk headroom beats swap for this build;
# compile jobs/memory are capped instead.
if [ ! -f /swapfile-verde ]; then
  sudo fallocate -l 4G /swapfile-verde || sudo dd if=/dev/zero of=/swapfile-verde bs=1M count=4096
  sudo chmod 600 /swapfile-verde
  sudo mkswap /swapfile-verde
  sudo swapon /swapfile-verde || true
fi
df -h /
free -h || true
