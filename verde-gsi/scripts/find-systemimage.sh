#!/usr/bin/env bash
# Print best system.img under $1 (rom): exclude obj/, shallowest then largest.
set -euo pipefail
ROM_DIR="${1:?rom dir}"
python3 - "$ROM_DIR" <<'PY'
import sys
from pathlib import Path
rom = Path(sys.argv[1])
cands = [p for p in rom.glob("out/**/system.img") if "/obj/" not in str(p) and p.is_file()]
for p in cands:
    print(f"candidate {p} size={p.stat().st_size}", file=sys.stderr)
if not cands:
    print("NO-SYSTEMIMAGE", file=sys.stderr); sys.exit(1)
cands.sort(key=lambda p: (len(p.parts), -p.stat().st_size))
print(cands[0])
PY
