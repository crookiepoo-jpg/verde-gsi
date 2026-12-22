#!/bin/bash
# v1.2.0: keep /usr/lib/jvm (deps no longer reinstalls JDK via apt).
set -euo pipefail
echo "free-disk start free_gb=$(df -BG --output=avail / | tail -1 | tr -dc '0-9')"
sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc /usr/local/share/boost /opt/hostedtoolcache /usr/share/swift /usr/local/.ghcup /opt/microsoft /usr/share/miniconda /usr/local/share/powershell /opt/az /usr/share/az_* /usr/local/share/chromium /opt/google /home/runner/.rustup /home/runner/.cargo /var/lib/snapd /usr/share/doc /usr/local/lib/node_modules 2>/dev/null || true
sudo swapoff -a 2>/dev/null || true; sudo rm -f /mnt/swapfile 2>/dev/null || true
sudo docker image prune -af 2>/dev/null || true
sudo apt-get clean 2>/dev/null || true
df -h /
