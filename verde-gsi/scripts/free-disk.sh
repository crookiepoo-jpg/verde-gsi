#!/bin/bash
set -euo pipefail
echo "free-disk start free_gb=$(df -BG --output=avail / | tail -1 | tr -dc '0-9')"
sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc /usr/local/share/boost /opt/hostedtoolcache/CodeQL 2>/dev/null || true
sudo docker image prune -af 2>/dev/null || true
sudo apt-get clean 2>/dev/null || true
df -h /
