#!/usr/bin/env bash
# Local phase orchestrator (workflow runs phases as separate steps).
# Manual only. No device contact.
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
echo "build OK artifact/ ready"
