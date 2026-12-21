#!/bin/bash
set -euo pipefail
ROM=${1:-rom}
IMG=$(find "$ROM/out" -name system.img -not -path "*/obj/*" -printf "%s %p\n" 2>/dev/null | sort -nr | head -1 | cut -d" " -f2-)
if [ -z "${IMG:-}" ]; then echo "NO-SYSTEMIMAGE" >&2; find "$ROM/out" -maxdepth 4 2>/dev/null | head -50 >&2; exit 1; fi
echo "$IMG"
