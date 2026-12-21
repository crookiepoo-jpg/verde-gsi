#!/usr/bin/env python3
"""Generate zz-verde-minimal.xml removing projects a Treble GSI never builds.
Remove-project deduped by name, optional=true, mixed-name skip, core guard."""
import sys, xml.etree.ElementTree as ET
from pathlib import Path

CORE = {"device/phh/treble", "vendor/lineage", "frameworks/base", "build/make", "system/core"}
KEEP_PREFIX = ("device/phh/", "device/generic/arm64", "device/generic/armv7", "device/generic/common",
               "device/lineage/", "vendor/lineage", "vendor/hardware_overlay", "vendor/phh",
               "hardware/interfaces", "hardware/libhardware", "hardware/ril", "hardware/google/interfaces")
DENY_PREFIX = ("kernel/", "cts", "test/", "sdk", "developers/", "device/sample", "device/common",
               "device/google/", "device/generic/goldfish", "device/generic/cuttlefish",
               "device/generic/x86", "device/generic/art", "device/generic/car", "device/generic/trusty",
               "hardware/qcom/", "hardware/google/", "hardware/broadcom/", "hardware/nxp/",
               "prebuilts/ndk", "prebuilts/gcc", "prebuilts/vndk", "prebuilts/abi-dumps",
               "prebuilts/module_sdk", "prebuilts/clang/host/darwin", "external/OpenCL-CTS")
DENY_EXACT = {"device/qcom/sepolicy", "device/qcom/sepolicy-legacy-um"}

def denied(path):
    if path in CORE or path.startswith(KEEP_PREFIX):
        return False
    if path in DENY_EXACT or path.startswith(DENY_PREFIX):
        return True
    if path.startswith("device/") and not path.startswith(("device/phh", "device/generic", "device/lineage")):
        return True
    if path.startswith("vendor/") and not path.startswith(("vendor/lineage", "vendor/hardware_overlay", "vendor/phh", "vendor/vndk")):
        return True
    return False

def collect(rom):
    projects, seen_files = {}, set()
    def parse(f):
        f = Path(f)
        if not f.is_file() or str(f) in seen_files:
            return
        seen_files.add(str(f))
        try:
            root = ET.parse(f).getroot()
        except ET.ParseError:
            return
        for inc in root.iter("include"):
            name = inc.get("name", "")
            for base in (rom / ".repo" / "manifests", f.parent):
                parse(base / name)
        for p in root.iter("project"):
            path = p.get("path") or p.get("name", "")
            name = p.get("name", path)
            if path:
                projects[path] = name
    parse(rom / ".repo" / "manifest.xml")
    lm = rom / ".repo" / "local_manifests"
    if lm.is_dir():
        for f in sorted(lm.glob("*.xml")):
            if f.name != "zz-verde-minimal.xml":
                parse(f)
    return projects

def main():
    rom, logs = Path(sys.argv[1]), Path(sys.argv[2])
    projects = collect(rom)
    if not projects:
        print("MINIMAL-MANIFEST-FAIL no projects parsed"); return 1
    kept = {p: n for p, n in projects.items() if not denied(p)}
    removed = {p: n for p, n in projects.items() if denied(p)}
    missing_core = CORE - set(kept)
    if missing_core:
        print(f"MINIMAL-MANIFEST-FAIL core would be removed: {sorted(missing_core)}")
        (rom.parent / "failure" / "minimal-manifest.txt").write_text(str(sorted(missing_core)))
        return 1
    kept_names, remove_names, skip_mixed = set(kept.values()), {}, []
    for path, name in sorted(removed.items()):
        if name in kept_names:
            skip_mixed.append((path, name))
        else:
            remove_names.setdefault(name, []).append(path)
    lm = rom / ".repo" / "local_manifests"; lm.mkdir(parents=True, exist_ok=True)
    lines = ['<?xml version="1.0" encoding="UTF-8"?>', "<manifest>"]
    for name, paths in sorted(remove_names.items()):
        lines.append(f'  <!-- {", ".join(paths)} -->')
        lines.append(f'  <remove-project name="{name}" optional="true"/>')
    lines.append("</manifest>")
    (lm / "zz-verde-minimal.xml").write_text("\n".join(lines) + "\n")
    logs.mkdir(parents=True, exist_ok=True)
    report = [f"minimal-manifest total={len(projects)} kept={len(kept)} removed={len(removed)} "
              f"remove_names={len(remove_names)} skip_mixed={len(skip_mixed)}"]
    report += [f"REMOVE {p} ({n})" for p, n in sorted(removed.items())]
    report += [f"SKIP-MIXED {p} ({n})" for p, n in skip_mixed]
    (logs / "minimal-manifest.txt").write_text("\n".join(report) + "\n")
    (logs / "kept-projects.txt").write_text("\n".join(sorted(kept)) + "\n")
    print(report[0] + f" -> {lm / 'zz-verde-minimal.xml'}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
