#!/usr/bin/env python3
import os, pathlib, shutil, subprocess, sys
rom=pathlib.Path(sys.argv[1]); kept=[tuple((l.split("\t")+[""])[:2]) for l in pathlib.Path(sys.argv[2]).read_text().splitlines() if l.strip()]
batch=int(os.environ.get("SYNC_BATCH","15")); jobs=os.environ.get("SYNC_JOBS","4")
keep_git={"LineageOS_gsi","device/phh/treble","vendor/lineage","frameworks/base","build/make","system/core"}
def free_gb():
    s=os.statvfs("/"); return s.f_bavail*s.f_frsize//(1024**3)
def sync(projects,j):
    projects=[p[0] if isinstance(p,tuple) else p for p in projects]
    cmd=["repo","sync","-c","--force-sync","--optimized-fetch","--no-tags","--no-clone-bundle","--prune","--retry-fetches=5",f"-j{j}"]+projects
    print("+ repo sync",f"-j{j}",f"<{len(projects)} projects>",flush=True)
    return subprocess.run(cmd,cwd=rom).returncode
batches=[kept[i:i+batch] for i in range(0,len(kept),batch)] or [[]]
for idx,projects in enumerate(batches,1):
    if free_gb()<12:
        print(f"DISK-GUARD-FAIL phase=sync free_gb={free_gb()}"); sys.exit(1)
    rc=sync(projects,jobs)
    if rc: print(f"WARN batch {idx}/{len(batches)} rc={rc}; retry -j2"); rc=sync(projects,"2")
    if rc:
        # Per-project fallback: one bad project must not kill the whole sync.
        bad=[]
        for p in projects:
            if sync([p],"1"): bad.append(p)
        if bad: print("ERROR sync failed projects:",",".join(bad)); sys.exit(1)
    pruned=0
    for p,name in projects:
        if p in keep_git: continue
        # repo stores bare objects by project NAME, not checkout path:
        # path-only pruning missed most stores and disk filled (run12).
        for key in {p,name}:
            if not key: continue
            obj=rom/".repo/project-objects"/(key+".git")
            if obj.exists(): shutil.rmtree(obj,ignore_errors=True); pruned+=1
    print(f"batch {idx}/{len(batches)} OK pruned_stores={pruned} free_gb={free_gb()}",flush=True)
