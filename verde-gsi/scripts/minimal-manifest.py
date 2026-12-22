#!/usr/bin/env python3
import sys, pathlib, xml.etree.ElementTree as ET
rom, report, kept_file = map(pathlib.Path, sys.argv[1:4])
projects=[]
for f in sorted((rom/".repo/manifests").rglob("*.xml"))+sorted((rom/".repo/local_manifests").glob("*.xml")):
    if f.name=="zz-verde-minimal.xml": continue
    try: root=ET.parse(f).getroot()
    except Exception: continue
    for p in root.iter("project"):
        if p.get("path") and p.get("name"): projects.append((p.get("path"),p.get("name")))
projects=sorted(set(projects))
DENY=("kernel/","cts","test/","sdk","device/google/","device/generic/goldfish","device/generic/cuttlefish","hardware/qcom/","device/qcom/","hardware/google/","prebuilts/ndk","prebuilts/gcc","prebuilts/vndk","external/OpenCL-CTS","external/chromium","prebuilts/abi-dumps","tools/test","prebuilts/clang-tools","prebuilts/go","prebuilts/bazel","prebuilts/remoteexecution-client","prebuilts/module_sdk","prebuilts/prebuiltapks","prebuilts/android-emulator","prebuilts/qemu-kernel","prebuilts/runtime","device/sample","external/OpenCL-Headers","hardware/nxp/","hardware/broadcom/","hardware/mediatek/","device/mediatek/","device/","hardware/","vendor/","development/","platform_testing/","external/robolectric","external/mockito","prebuilts/misc","prebuilts/simpleperf","external/icu/tools","packages/apps/TV","packages/apps/Car")
KEEP=("device/phh/","device/generic/arm","device/generic/common","device/lineage/","vendor/lineage","frameworks/base","build/","system/core","hardware/interfaces","hardware/libhardware","hardware/lineage/","hardware/ril")
CORE={"device/phh/treble","vendor/lineage","frameworks/base","build/make","system/core"}
kept=[]; removed=[]
for path,name in projects:
    if path in CORE or any(path.startswith(k) for k in KEEP): kept.append((path,name))
    elif any(path.startswith(d) for d in DENY): removed.append((path,name))
    else: kept.append((path,name))
kept_names={n for _,n in kept}; kept_paths={p for p,_ in kept}; by_name={}
for path,name in removed:
    if name in kept_names or path in kept_paths: continue  # SKIP-MIXED: removing by name would kill kept path
    by_name.setdefault(name,[]).append(path)
out=rom/".repo/local_manifests/zz-verde-minimal.xml"; out.parent.mkdir(parents=True,exist_ok=True)
lines=['<?xml version="1.0" encoding="UTF-8"?>','<manifest>']
for name,paths in sorted(by_name.items()):
    lines.append(f'  <!-- {",".join(paths)} -->')
    lines.append(f'  <remove-project name="{name}" optional="true"/>')
lines.append('</manifest>'); out.write_text("\n".join(lines)+"\n")
kept_file.write_text("\n".join(p+"\t"+n for p,n in kept)+"\n")
report.write_text(f"minimal-manifest total={len(projects)} kept={len(kept)} removed={len(removed)} remove_names={len(by_name)}\n"+"\n".join(f"REMOVE {p} ({n})" for p,n in removed)+"\n")
print(report.read_text().splitlines()[0])
