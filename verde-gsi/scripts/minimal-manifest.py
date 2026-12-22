#!/usr/bin/env python3
import sys, pathlib, xml.etree.ElementTree as ET
rom, report, kept_file = map(pathlib.Path, sys.argv[1:4])
projects=[]
for f in sorted((rom/".repo/manifests").rglob("*.xml"))+sorted((rom/".repo/local_manifests").glob("*.xml")):
    if f.name=="zz-verde-minimal.xml": continue
    try: root=ET.parse(f).getroot()
    except Exception: continue
    for p in root.iter("project"):
        if p.get("path") and p.get("name"):
            groups=frozenset(g.strip() for g in (p.get("groups") or "").split(",") if g.strip())
            projects.append((p.get("path"),p.get("name"),groups))
# Merge duplicate path/name, union of groups (a disabled tag anywhere wins).
merged={}
for path,name,groups in projects: merged.setdefault((path,name),set()).update(groups)
projects=sorted((path,name,frozenset(g)) for (path,name),g in merged.items())
# repo init runs -g default,-darwin,-mips,-notdefault (sync.sh). Explicitly
# syncing a project in a disabled group dies: "project group must be enabled
# for project prebuilts/clang/host/darwin-x86" (run16 unit9/133, free120G).
DISABLED_GROUPS={"darwin","platform-darwin","windows","platform-windows","mips","notdefault"}
def disabled_host(path,groups):
    if groups & DISABLED_GROUPS: return True
    return any(seg.startswith(("darwin","windows")) for seg in path.split("/"))
DENY=("kernel/","cts","test/","sdk","device/google/","device/generic/goldfish","device/generic/cuttlefish","hardware/qcom/","device/qcom/","hardware/google/","prebuilts/ndk","prebuilts/gcc","prebuilts/vndk","external/OpenCL-CTS","external/chromium","prebuilts/abi-dumps","tools/test","prebuilts/clang-tools","prebuilts/bazel","prebuilts/remoteexecution-client","prebuilts/module_sdk","prebuilts/prebuiltapks","prebuilts/android-emulator","prebuilts/qemu-kernel","prebuilts/runtime","device/sample","external/OpenCL-Headers","hardware/nxp/","hardware/broadcom/","hardware/mediatek/","device/mediatek/","device/","hardware/","vendor/","development/","platform_testing/","external/robolectric","external/mockito","prebuilts/misc","prebuilts/simpleperf","external/icu/tools","packages/apps/TV","packages/apps/Car")
# run20: prebuilts/go is soong GOROOT (rc127 when denied); treble_manifest
# vendor projects are inherited by device/phh/treble product makefiles.
KEEP=("device/phh/","device/generic/arm","device/generic/common","device/lineage/","vendor/lineage","frameworks/base","build/","system/core","hardware/interfaces","hardware/libhardware","hardware/lineage/","hardware/ril","prebuilts/go/","treble_app","vendor/hardware_overlay","vendor/interfaces","vendor/lptools","vendor/magisk","vendor/vndk-tests","packages/apps/QcRilAm","hardware/oplus/","LineageOS_gsi")
CORE={"device/phh/treble","vendor/lineage","frameworks/base","build/make","system/core"}
kept=[]; removed=[]
for path,name,groups in projects:
    if disabled_host(path,groups): removed.append((path,name))  # DISABLED-GROUP: never explicit-sync
    elif path in CORE or any(path.startswith(k) for k in KEEP): kept.append((path,name))
    elif any(path.startswith(d) for d in DENY): removed.append((path,name))
    else: kept.append((path,name))
kept_names={n for _,n in kept}; kept_paths={p for p,_ in kept}; by_name={}; mixed=[]
for path,name in removed:
    if path in kept_paths: continue
    if name in kept_names: mixed.append((path,name)); continue  # shared-name twin (rust/jdk/clang host): path-scoped remove below
    by_name.setdefault(name,[]).append(path)
out=rom/".repo/local_manifests/zz-verde-minimal.xml"; out.parent.mkdir(parents=True,exist_ok=True)
lines=['<?xml version="1.0" encoding="UTF-8"?>','<manifest>']
# run25: phone ship reverted sync.sh to pre-v1.2.6, treble_app master fetch
# died again. zz- local manifest is processed last; extend-project pins
# revision=main regardless of treble.xml/sed state. Upstream renamed
# master->main (master 404); other master projects stay untouched.
lines.append('  <extend-project name="TrebleDroid/treble_app" revision="main"/>')
for name,paths in sorted(by_name.items()):
    lines.append(f'  <!-- {",".join(paths)} -->')
    lines.append(f'  <remove-project name="{name}" optional="true"/>')
for path,name in sorted(mixed):
    lines.append(f'  <!-- mixed-twin {path} -->')
    lines.append(f'  <remove-project name="{name}" path="{path}" optional="true"/>')
lines.append('</manifest>'); out.write_text("\n".join(lines)+"\n")
kept_file.write_text("\n".join(p+"\t"+n for p,n in kept)+"\n")
report.write_text(f"minimal-manifest total={len(projects)} kept={len(kept)} removed={len(removed)} remove_names={len(by_name)} mixed_twins={len(mixed)}\n"+"\n".join(f"REMOVE {p} ({n})" for p,n in removed)+"\n")
print(report.read_text().splitlines()[0])
