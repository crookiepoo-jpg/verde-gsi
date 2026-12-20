#!/usr/bin/env bash
# Free a64 GSI build for verde. Artifact only: no device contact, no flash.
# v1.0.1: split into phases (deps/sync/patch/compile/verify), each with its
# own log. The workflow runs phases as separate steps so a killed runner
# still leaves per-phase logs; this script runs them in order locally.
set -euo pipefail
export BRANCH="${1:-lineage-23.2}"
export PATCH_COMMIT="${2:-7bf212f449d1aa253ebc97b1ab3c4924be88effa}"
ROOT="$PWD"; export ROOT
mkdir -p "$ROOT/logs" "$ROOT/artifact" "$ROOT/failure"
run_phase() {
  echo "===== phase $1 ====="
  bash "$ROOT/scripts/$1.sh" 2>&1 | tee "$ROOT/logs/$1.log"
}
run_phase deps
run_phase sync
run_phase patch
run_phase compile
echo "===== phase verify ====="
BPF_FALLBACK="$(cut -d= -f2 "$ROOT/logs/bpf.txt" 2>/dev/null || echo unknown)"
bash "$ROOT/scripts/verify-image.sh" "$ROOT/rom" "$ROOT/artifact" \
  "$BPF_FALLBACK" "$PATCH_COMMIT" "$BRANCH" 2>&1 | tee "$ROOT/logs/verify.log"
echo "BUILD OK artifact in $ROOT/artifact"
