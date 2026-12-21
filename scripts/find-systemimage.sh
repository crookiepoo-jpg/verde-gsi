#!/usr/bin/env bash
# Locate the built system.img. Chosen path -> stdout, diagnostics -> stderr.
# Exit 1 (NO-SYSTEMIMAGE) if none: a green run with no image is a failure.
# Usage: find-systemimage.sh <tree> [product-out-dir]
set -euo pipefail
TREE="${1:?usage: find-systemimage.sh <tree> [product-out-dir]}"
PRODUCT_OUT="${2:-}"

if [ -n "$PRODUCT_OUT" ] && [ -f "$PRODUCT_OUT/system.img" ]; then
  echo "systemimage candidates: $PRODUCT_OUT/system.img (PRODUCT_OUT)" >&2
  echo "$PRODUCT_OUT/system.img"
  exit 0
fi

# Also honour a product-out recorded by the compile phase.
RECORDED="$(dirname "$TREE")/logs/product-out.txt"
if [ -z "$PRODUCT_OUT" ] && [ -f "$RECORDED" ]; then
  P="$(head -n1 "$RECORDED" 2>/dev/null || true)"
  if [ -n "$P" ] && [ -f "$P/system.img" ]; then
    echo "systemimage candidates: $P/system.img (recorded PRODUCT_OUT)" >&2
    echo "$P/system.img"
    exit 0
  fi
fi

python3 - "$TREE" <<'PY'
import os, sys
tree = sys.argv[1]
roots = [os.path.join(tree, "out", "target", "product"),
         os.path.join(tree, "out")]
seen, cands = set(), []
for root in roots:
    if not os.path.isdir(root):
        continue
    for dirpath, dirnames, filenames in os.walk(root):
        # Skip intermediate object trees; they are not the final image.
        dirnames[:] = [d for d in dirnames if d != "obj"]
        if "system.img" in filenames:
            p = os.path.join(dirpath, "system.img")
            if p in seen:
                continue
            seen.add(p)
            try:
                size = os.path.getsize(p)
            except OSError:
                size = 0
            if size > 0:
                depth = p.count(os.sep)
                cands.append((depth, -size, p, size))
if not cands:
    print("NO-SYSTEMIMAGE no system.img under %s/out" % tree, file=sys.stderr)
    out = os.path.join(tree, "out")
    if os.path.isdir(out):
        print("--- out/ listing (maxdepth 4) ---", file=sys.stderr)
        for dirpath, dirnames, filenames in os.walk(out):
            rel = os.path.relpath(dirpath, out)
            depth = 0 if rel == "." else rel.count(os.sep) + 1
            if depth > 4:
                dirnames[:] = []
                continue
            for name in sorted(dirnames + filenames)[:50]:
                print(os.path.join(rel, name), file=sys.stderr)
    else:
        print("--- %s does not exist; compile produced no out/ ---" % out,
              file=sys.stderr)
    sys.exit(1)
cands.sort()  # shallowest first, then largest
for depth, negsize, p, size in cands:
    print("systemimage candidate depth=%d size=%d %s" % (depth, size, p),
          file=sys.stderr)
print(cands[0][2])
PY
