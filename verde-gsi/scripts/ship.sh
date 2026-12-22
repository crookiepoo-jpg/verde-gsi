#!/bin/sh
# Exact CORE 4-part push for GSI. CLI only, diverged-safe, never force.
set -eu
cd "$(git rev-parse --show-toplevel)"
echo "[1/4] Unpacking"
git fetch origin
STASH=0
if [ -n "$(git status --porcelain)" ]; then git stash push -u -m ops-ship-autostash; STASH=1; fi
if ! git pull --rebase; then git rebase --abort || true; [ "$STASH" = 1 ] && git stash pop || true; echo "VERDICT OPS-SHIP-FAIL kind=gsi reason=git-pull-rebase"; echo "ERROR resolve then rerun ship"; exit 1; fi
if [ "$STASH" = 1 ] && ! git stash pop; then echo "VERDICT OPS-SHIP-FAIL kind=gsi reason=git-stash-conflict-kept"; echo "ERROR stash kept, nothing lost"; exit 1; fi
ZIP=$(ls -v ~/downloads/verde-gsi-build-v*.zip 2>/dev/null | tail -1 || true)
if [ -n "$ZIP" ]; then
  # run25: newest zip on phone was stale (<=v1.2.5 payload) and update
  # reverted remote sync.sh fixes. Never let an older zip downgrade repo.
  zipver=$(basename "$ZIP" | sed 's/^verde-gsi-build-v//; s/\.zip$//')
  curver=$(tr -d ' \n' < verde-gsi/version.txt 2>/dev/null || echo 0)
  newest=$(printf '%s\n%s\n' "$curver" "$zipver" | sort -V | tail -1)
  if [ "$newest" = "$curver" ] && [ "$curver" != "$zipver" ]; then
    echo "VERDICT SHIP-SKIP-STALE-ZIP zip=$zipver repo=$curver keeping-remote-payload"
  else
    unzip -o "$ZIP" -d ~/downloads >/dev/null; bash ~/downloads/verde-gsi-build/install.sh >/dev/null; verde-gsi-build update "$PWD"
  fi
fi
echo "[2/4] Committing"
git add -A
git commit -m "verde-gsi-build ship" || echo "nothing to commit"
echo "[3/4] Pushing"
git push || { git pull --rebase && git push; }
echo "[4/4] Building"
gh workflow run build-a64-gsi.yml --ref main
gh run list --limit 3
