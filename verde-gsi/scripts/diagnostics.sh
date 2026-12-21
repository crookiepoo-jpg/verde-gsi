#!/usr/bin/env bash
set -uo pipefail
. "$(dirname "$0")/common.sh"
echo "diagnostics free_gb=$(free_gb)"; df -h "$ROOT" || true
du -sh "$ROM" "$ARTIFACT" "$LOGS" 2>/dev/null || true
ls -lh "$ARTIFACT" "$LOGS" 2>/dev/null || true
cat "$ROOT/failure/"* 2>/dev/null || true
