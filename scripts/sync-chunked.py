#!/usr/bin/env python3
"""Chunked repo sync with per-batch git-object pruning (v1.0.4).

Why: one monolithic `repo sync` peaks at worktree + ALL .repo git
objects (117G rom/, disk full at free_gb=1 on a 145G runner).
Syncing in batches and deleting each batch's object store after
checkout caps peak at worktree + one batch + patch-target objects.

Patch-target projects keep their git objects: apply-patches.sh
runs `git am` in them. The keep set is derived from the pinned
LineageOS_gsi patches/ directory names (frameworks_base ->
frameworks/base) matched against manifest paths, plus treble core.
Everything else loses .git after checkout; the build does not need
it (patch phase deletes .repo wholesale before compile anyway).

Disk guard runs BEFORE the disk is full: prune caches under 30G
free, stop cleanly under 18G free with DISK-GUARD-FAIL + a du
report, instead of the old 3G stop that let the runner die.
"""
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

def load_minimal():
    # minimal-manifest.py is not an importable module name; load it
    # by path so collect_projects/is_removed stay single-source.
    import importlib.util
    spec = importlib.util.spec_from_file_location(
        "minimal_manifest",
        Path(__file__).resolve().parent / "minimal-manifest.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


BATCH = int(os.environ.get("SYNC_BATCH", "40"))
JOBS = os.environ.get("SYNC_JOBS", "2")
PRUNE_FREE_GB = int(os.environ.get("DISK_PRUNE_GB", "30"))
STOP_FREE_GB = int(os.environ.get("DISK_STOP_GB", "18"))

CORE_KEEP_GIT = (
    "device/phh/treble", "vendor/hardware_overlay", "vendor/lineage",
    "treble_app", "treble_adapter", "build/make", "build/soong",
    # v1.0.6: repo sync owns rom/LineageOS_gsi (treble_manifest
    # project); keep its git so patch.sh can pin PATCH_COMMIT.
    "LineageOS_gsi",
)


def free_gb(path="/"):
    return shutil.disk_usage(path).free // (1024 ** 3)


def patch_keep_paths(tree, project_paths, root=None):
    """Projects whose git objects must survive for git-am patching.

    v1.0.6: patch names come from the pinned clone OUTSIDE rom/
    ($PATCH_SRC, default <root>/LineageOS_gsi-patches). Pre-cloning
    into rom/LineageOS_gsi collided with repo sync, which owns that
    path via treble_manifest ("unsupported checkout state")."""
    keep = set()
    candidates = []
    if os.environ.get("PATCH_SRC"):
        candidates.append(Path(os.environ["PATCH_SRC"]) / "patches")
    if root is not None:
        candidates.append(Path(root) / "LineageOS_gsi-patches" / "patches")
    candidates.append(Path(tree) / "LineageOS_gsi" / "patches")
    patches = next((c for c in candidates if c.is_dir()), candidates[-1])
    if patches.is_dir():
        by_underscore = {p.replace("/", "_"): p for p in project_paths}
        for entry in patches.iterdir():
            if entry.is_dir() and entry.name in by_underscore:
                keep.add(by_underscore[entry.name])
    for core in CORE_KEEP_GIT:
        for p in project_paths:
            if p == core or p.startswith(core + "/"):
                keep.add(p)
    return keep


def prune_project_objects(tree, path):
    """Delete one project's .repo object store + gitdir, keep files.

    Resolves worktree .git file -> .repo/projects/<path>.git ->
    objects symlink -> .repo/project-objects/<name>.git/objects.
    Only deletes paths inside <tree>/.repo. Returns bytes-ish count
    of paths removed (for logging/tests)."""
    tree = Path(tree).resolve()
    repo_dir = tree / ".repo"
    git_file = tree / path / ".git"
    removed = 0
    gitdir = None
    if git_file.is_file():
        for line in git_file.read_text(errors="ignore").splitlines():
            if line.startswith("gitdir:"):
                raw = line.split(":", 1)[1].strip()
                gitdir = (git_file.parent / raw).resolve() \
                    if not os.path.isabs(raw) else Path(raw)
    elif git_file.is_dir():
        gitdir = git_file
    if gitdir is not None:
        objects = gitdir / "objects"
        try:
            target = objects.resolve()
        except OSError:
            target = None
        if target is not None and repo_dir in target.parents \
                and target.exists():
            shutil.rmtree(target, ignore_errors=True)
            removed += 1
        if repo_dir in gitdir.parents and gitdir.exists():
            shutil.rmtree(gitdir, ignore_errors=True)
            removed += 1
    if git_file.is_file():
        git_file.unlink()
        removed += 1
    return removed


def prune_caches():
    for cmd in (["sudo", "apt-get", "clean"],
                ["sudo", "docker", "image", "prune", "-af"]):
        subprocess.run(cmd, capture_output=True)
    for p in (Path.home() / ".cache" / "pip",
              Path.home() / ".cache" / "yarn"):
        shutil.rmtree(p, ignore_errors=True)


def disk_check(root, phase):
    free = free_gb("/")
    print(f"disk-guard phase={phase} free_gb={free} "
          f"prune_below={PRUNE_FREE_GB} stop_below={STOP_FREE_GB}",
          flush=True)
    if free < PRUNE_FREE_GB:
        prune_caches()
        free = free_gb("/")
        print(f"disk-guard after prune free_gb={free}", flush=True)
    if free < STOP_FREE_GB:
        msg = (f"DISK-GUARD-FAIL phase={phase} free_gb={free} "
               f"stop_below={STOP_FREE_GB} stopping sync cleanly")
        print(msg, flush=True)
        fail = Path(root) / "failure"
        fail.mkdir(parents=True, exist_ok=True)
        (fail / "disk-guard.txt").write_text(msg + "\n")
        subprocess.run(["df", "-h", "/"])
        subprocess.run(
            f"du -sh {root}/rom {root}/rom/.repo 2>/dev/null; "
            f"du -sh {root}/rom/* 2>/dev/null | sort -rh | head -20",
            shell=True)
        return False
    return True


def sync_batch(tree, paths, jobs):
    cmd = ["repo", "sync", "-c", "--force-sync", "--optimized-fetch",
           "--no-tags", "--no-clone-bundle", "--prune",
           "--retry-fetches=3", f"-j{jobs}"] + paths
    print("+ " + " ".join(cmd[:9]) + f" <{len(paths)} projects>",
          flush=True)
    env = dict(os.environ, GIT_LFS_SKIP_SMUDGE="1")
    proc = subprocess.Popen(cmd, cwd=tree, env=env)
    last = time.time()
    while proc.poll() is None:
        time.sleep(10)
        if time.time() - last >= 60:
            last = time.time()
            print(f"[hb] sync-batch disk_free_gb={free_gb('/')}",
                  flush=True)
        if free_gb("/") < STOP_FREE_GB:
            print(f"DISK-GUARD-FAIL phase=sync-batch "
                  f"free_gb={free_gb('/')} killing batch cleanly",
                  flush=True)
            proc.terminate()
            try:
                proc.wait(timeout=30)
            except subprocess.TimeoutExpired:
                proc.kill()
            return 97
    return proc.returncode


def main(argv):
    if len(argv) != 1:
        print("usage: sync-chunked.py <root>", file=sys.stderr)
        return 2
    root = Path(argv[0]).resolve()
    tree = root / "rom"
    mm = load_minimal()
    projects = mm.collect_projects(tree)
    if not projects:
        print("ERROR sync-chunked: no projects in manifest",
              file=sys.stderr)
        return 1
    kept = sorted(p for p in projects if not mm.is_removed(p))
    keep_git = patch_keep_paths(tree, kept, root)
    print(f"sync-chunked projects={len(kept)} batch={BATCH} "
          f"jobs={JOBS} keep_git={len(keep_git)} "
          f"free_gb={free_gb('/')}", flush=True)
    if not disk_check(root, "sync-start"):
        return 97
    batches = [kept[i:i + BATCH] for i in range(0, len(kept), BATCH)]
    for idx, batch in enumerate(batches, 1):
        rc = sync_batch(tree, batch, JOBS)
        if rc == 97:
            disk_check(root, "sync-batch-stop")
            return 97
        if rc != 0:
            print(f"WARN batch {idx}/{len(batches)} rc={rc}; "
                  "retry -j1", flush=True)
            rc = sync_batch(tree, batch, "1")
            if rc != 0:
                print(f"ERROR batch {idx} failed rc={rc}",
                      file=sys.stderr)
                return rc
        pruned = 0
        for path in batch:
            if path not in keep_git:
                pruned += prune_project_objects(tree, path)
        print(f"batch {idx}/{len(batches)} OK pruned_stores={pruned} "
              f"free_gb={free_gb('/')}", flush=True)
        if not disk_check(root, f"sync-batch-{idx}"):
            return 97
    print(f"sync OK projects={len(kept)} free_gb={free_gb('/')}",
          flush=True)
    subprocess.run(["df", "-h", "/"])
    subprocess.run(["du", "-sh", str(tree)])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
