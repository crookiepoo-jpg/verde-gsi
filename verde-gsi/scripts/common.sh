#!/bin/bash
set -euo pipefail
ROOT=$(pwd); ROM="$ROOT/rom"; LOGS="$ROOT/logs"; mkdir -p "$LOGS" "$ROOT/failure"
# shellcheck disable=SC1091
set -a; source "$ROOT/verde-gsi/config.env"; set +a
PATCH_SRC="$ROOT/LineageOS_gsi-patches"
free_gb(){ df -BG --output=avail / | tail -1 | tr -dc '0-9'; }
disk_guard(){ local phase=$1 min=${2:-$DISK_STOP_GB} f; f=$(free_gb); echo "disk-guard phase=$phase free_gb=$f min_gb=$min";
 if [ "$f" -lt "$min" ]; then echo "DISK-GUARD-FAIL phase=$phase free_gb=$f" | tee "$ROOT/failure/disk-guard.txt"; df -h /; du -sh "$ROM" 2>/dev/null || true; exit 1; fi; }
ensure_patch_src(){ if [ ! -d "$PATCH_SRC/.git" ]; then git clone --depth 1 https://github.com/MisterZtr/LineageOS_gsi "$PATCH_SRC" || true; fi; }
# Public run-page annotation on phase failure: log artifacts need auth,
# annotations do not. Tail only, no secrets in these logs.
phase_trap(){ local name=$1; trap 'rc=$?; if [ $rc -ne 0 ]; then echo "::error title=GSI-'"$name"'-FAIL rc=$rc::$(tail -c 900 "$LOGS/'"$name"'.log" 2>/dev/null | tr "\n" " ")"; fi' EXIT; }
