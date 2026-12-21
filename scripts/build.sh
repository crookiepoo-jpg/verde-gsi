#!/usr/bin/env bash
# Local phase orchestrator (workflow runs phases as separate steps).
# Manual only. No device contact. pipefail: a failed phase fails all.
set -euo pipefail
cd "$(dirname "$0")/.."
export ROOT="$PWD"
bash scripts/free-disk.sh
bash scripts/deps.sh
bash scripts/sync.sh
bash scripts/patch.sh
bash scripts/compile.sh
bash scripts/verify-image.sh "$PWD/rom" "$PWD/artifact" \
  "${BPF_FALLBACK:-unknown}" "${PATCH_COMMIT:-unknown}" "${BRANCH:-lineage-23.2}"
test -s artifact/lineage-23.2-verde-a64_bvN4-ext4.img.xz
echo "build OK artifact/ ready"
ls -lh artifact/
