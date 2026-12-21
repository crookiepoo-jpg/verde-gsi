#!/usr/bin/env python3
# Chunked minimal sync v1.2.3: huge units FIRST (fail fast on disk),
# small batches, huge projects solo,
# object-store prune after every unit, free-disk before/after each unit.
import os, pathlib, shutil, subprocess, sys, time
rom=pathlib.Path(sys.argv[1]); kept=[tuple((l.split("\t")+[""])[:2]) for l in pathlib.Path(sys.argv[2]).read_text().splitlines() if l.strip()]
batch=int(os.environ.get("SYNC_BATCH","8")); jobs=os.environ.get("SYNC_JOBS","3")
# Defensive: repo init disables darwin/mips/notdefault groups; explicit sync
# of e.g. prebuilts/clang/host/darwin-x86 fails "project group must be
# enabled" (run16). Drop disabled-host paths even from a stale kept file.
def disabled_host(path):
    return any(seg.startswith(("darwin","windows")) for seg in path.split("/"))
skipped=[p for p in kept if disabled_host(p[0])]
kept=[p for p in kept if not disabled_host(p[0])]
for p in skipped: print(f"skip-disabled-host {p[0]}",flush=True)
keep_git={"LineageOS_gsi","device/phh/treble","vendor/lineage","frameworks/base","build/make","system/core"}
HUGE=("prebuilts/clang","prebuilts/rust","prebuilts/jdk","external/icu","external/skia","external/llvm","frameworks/base","system/core","packages/apps/Settings","vendor/lineage","art","libcore","external/conscrypt")
def free_gb():
    s=os.statvfs("/"); return s.f_bavail*s.f_frsize//(1024**3)
def sync(projects,j):
    projects=[p[0] if isinstance(p,tuple) else p for p in projects]
    cmd=["repo","sync","-c","--force-sync","--optimized-fetch","--no-tags","--no-clone-bundle","--prune","--retry-fetches=5",f"-j{j}"]+projects
    print("+ repo sync",f"-j{j}",f"<{len(projects)} projects> free_gb={free_gb()}",flush=True)
    return subprocess.run(cmd,cwd=rom).returncode
def prune(projects):
    n=0
    for p,name in projects:
        if p in keep_git: continue
        # repo stores bare objects by project NAME, not checkout path.
        for key in {p,name}:
            if not key: continue
            obj=rom/".repo/project-objects"/(key+".git")
            if obj.exists(): shutil.rmtree(obj,ignore_errors=True); n+=1
    return n
units=[]; buf=[]
for p in kept:
    if any(p[0]==h or p[0].startswith(h+"/") for h in HUGE):
        if buf: units.append(buf); buf=[]
        units.append([p])
    else:
        buf.append(p)
        if len(buf)>=batch: units.append(buf); buf=[]
if buf: units.append(buf)
units.sort(key=lambda u: 0 if len(u)==1 and any(u[0][0]==h or u[0][0].startswith(h+'/') for h in HUGE) else 1)
done=[]
for idx,projects in enumerate(units,1):
    if free_gb()<25:
        print(f"low-disk prune-all-done pruned_stores={prune(done)} free_gb={free_gb()}",flush=True)
    if free_gb()<10:
        print(f"DISK-GUARD-FAIL phase=sync unit={idx}/{len(units)} free_gb={free_gb()}"); sys.exit(1)
    rc=sync(projects,jobs)
    # Transient promisor/RPC stalls (run18 clang curl28) retry -j1 w/ backoff.
    for attempt,wait in enumerate((20,40,80),1):
        if not rc: break
        print(f"WARN unit {idx}/{len(units)} rc={rc} free_gb={free_gb()}; transient-retry {attempt}/3 -j1 in {wait}s",flush=True)
        time.sleep(wait); rc=sync(projects,"1")
    if rc:
        # Per-project fallback: one bad project must not kill the whole sync.
        bad=[]
        for p in projects:
            rc=1
            for attempt,wait in enumerate((0,30,60)):
                if wait: time.sleep(wait)
                rc=sync([p],"1")
                if not rc: break
            if rc: bad.append(p[0])
            else: prune([p]); done.append(p)
        if bad: print("ERROR sync failed projects:",",".join(bad),f"free_gb={free_gb()}"); sys.exit(1)
    else:
        pruned=prune(projects); done.extend(projects)
        print(f"unit {idx}/{len(units)} OK pruned_stores={pruned} free_gb={free_gb()}",flush=True)
print(f"sync-chunked OK units={len(units)} projects={len(kept)} free_gb={free_gb()}")
