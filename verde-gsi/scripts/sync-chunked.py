#!/usr/bin/env python3
"""Chunked repo sync: batches of 40, prune .repo object stores per batch."""
import os, shutil, subprocess, sys
from pathlib import Path

CORE_KEEP_GIT = {"LineageOS_gsi", "device/phh/treble", "vendor/lineage",
                 "frameworks/base", "build/make", "system/core"}

def free_gb(p):
    st = os.statvfs(p); return st.f_bavail * st.f_frsize // (1024 ** 3)

def keep_git_set(root, rom):
    keep = set(CORE_KEEP_GIT)
    for base in (Path(os.environ.get("PATCH_SRC", root / "LineageOS_gsi-patches")),
                 root / "LineageOS_gsi-patches", rom / "LineageOS_gsi"):
        patches = base / "patches"
        if patches.is_dir():
            for d in patches.iterdir():
                if d.is_dir():
                    keep.add(d.name.replace("_", "/"))
            break
    return keep

def prune_batch(rom, batch, keep):
    pruned = 0
    for path in batch:
        if path in keep:
            continue
        for store in (rom / ".repo" / "projects" / (path + ".git"),
                      rom / ".repo" / "project-objects" / path):
            if store.exists():
                shutil.rmtree(store, ignore_errors=True); pruned += 1
    return pruned

def main():
    rom, logs = Path(sys.argv[1]), Path(sys.argv[2])
    root = rom.parent
    kept = [l.strip() for l in (logs / "kept-projects.txt").read_text().splitlines() if l.strip()]
    keep = keep_git_set(root, rom)
    batch_size = int(os.environ.get("SYNC_BATCH", "40"))
    batches = [kept[i:i + batch_size] for i in range(0, len(kept), batch_size)]
    print(f"sync-chunked projects={len(kept)} batch={batch_size} keep_git={len(keep)} free_gb={free_gb(root)}")
    env = dict(os.environ, GIT_LFS_SKIP_SMUDGE="1")
    for idx, batch in enumerate(batches, 1):
        free = free_gb(root)
        if free < 30:
            for c in (Path.home() / ".cache" / "pip", Path.home() / ".npm"):
                shutil.rmtree(c, ignore_errors=True)
            free = free_gb(root)
        if free < 18:
            msg = f"DISK-GUARD-FAIL phase=sync free_gb={free} stopping sync cleanly"
            print(msg); (root / "failure").mkdir(exist_ok=True)
            (root / "failure" / "disk-guard.txt").write_text(msg + "\n")
            return 1
        rc = 1
        for jobs in ("2", "1"):
            cmd = ["repo", "sync", "-c", "--force-sync", "--optimized-fetch", "--no-tags",
                   "--no-clone-bundle", "--prune", "--retry-fetches=3", "-j" + jobs] + batch
            print(f"+ repo sync batch {idx}/{len(batches)} -j{jobs} <{len(batch)} projects>")
            rc = subprocess.run(cmd, cwd=rom, env=env).returncode
            if rc == 0:
                break
            print(f"WARN batch {idx}/{len(batches)} rc={rc} jobs={jobs}")
        if rc != 0:
            print(f"ERROR batch {idx} failed rc={rc}"); return rc
        pruned = prune_batch(rom, batch, keep)
        print(f"batch {idx}/{len(batches)} OK pruned_stores={pruned} free_gb={free_gb(root)}")
    print(f"sync-chunked OK free_gb={free_gb(root)}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
