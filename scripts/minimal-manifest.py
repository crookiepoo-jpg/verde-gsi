#!/usr/bin/env python3
"""Generate a minimal local manifest for the verde a64 GSI sync.

v1.0.4: the v1.0.3 sync filled the 145G runner disk (rom/ alone
117G, free_gb=1) even with partial/shallow clone, because checkout
fetches every blob <=10M and .repo objects duplicate the worktree.

Fix part 1 (this script): after `repo init` + treble_manifest clone,
parse the resolved manifest (default.xml + includes + local
manifests) and emit zz-verde-minimal.xml with <remove-project> for
projects a Treble GSI systemimage never builds: kernels, phone
device trees, vendor SoC trees, emulator/test/cts trees, and huge
prebuilts (ndk/gcc/vndk/...). Keep rules win over deny rules.
Names come from the actual manifest, so no stale hardcoded project
names; a project that is not in the manifest is never removed.

Fix part 2 is sync-chunked.py: sync in batches and prune each
batch's .repo git objects (except patch-target projects), so peak
disk is worktree + one batch, not worktree + all objects.

v1.0.5: v1.0.4 died in 3m56s before syncing anything:
  remove-project element specifies non-existent project:
  <remove-project name="LineageOS/android_device_qcom_sepolicy"/>
Several manifest paths share ONE project name (device/qcom/sepolicy
and device/qcom/sepolicy-legacy-um are both
LineageOS/android_device_qcom_sepolicy; same for the sepolicy_vndr
family). Emitting one <remove-project> per path removes the name
once, then the duplicate names a project that no longer exists and
repo aborts. Fix: dedupe remove-project by NAME (one element per
name, listing every path it covers) and mark each optional="true"
so a name already removed upstream can never abort the sync. A
name whose paths are mixed kept+removed is NOT removed at all
(remove-project acts on the name, so it would kill the kept path
too); it is reported as SKIP-MIXED and sync-chunked simply never
syncs the denied path.
"""
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

# Keep exceptions: checked before deny rules. Prefix match on path.
KEEP_PREFIXES = (
    "device/phh/",
    "device/lineage/",
    "device/generic/common",
    "device/generic/arm64",
    "device/generic/armv7-a-neon",
    "device/generic/x86_64",
    "vendor/lineage/",
    "vendor/hardware_overlay/",
    "vendor/phh/",
    "vendor/vndk/",
    "hardware/interfaces/",
    "hardware/libhardware",
    "hardware/ril/",
    "hardware/google/interfaces/",
    "treble_app",
    "treble_adapter",
    "prebuilts/clang/host/linux-x86",
    "prebuilts/rust/",
    "prebuilts/go/",
    "prebuilts/jdk/",
    "prebuilts/sdk/",
    "prebuilts/build-tools/",
    "prebuilts/cmake/",
    "prebuilts/python/",
    "external/chromium-webview",
    "packages/apps/",
)

# Deny prefixes: a GSI systemimage does not build these.
DENY_PREFIXES = (
    "kernel/",
    "device/",            # keep-list above rescues phh/generic/lineage
    "vendor/",            # keep-list rescues lineage/overlay/phh/vndk
    "hardware/qcom/",
    "hardware/intel/",
    "hardware/broadcom/",
    "hardware/invensense/",
    "hardware/nxp/",
    "hardware/rockchip/",
    "hardware/amlogic/",
    "hardware/mediatek/",
    "hardware/samsung/",
    "hardware/ti/",
    "hardware/st/",
    "hardware/marvell/",
    "hardware/google/",   # keep-list rescues hardware/google/interfaces
    "prebuilts/ndk",
    "prebuilts/gcc",
    "prebuilts/vndk",
    "prebuilts/abi-dumps",
    "prebuilts/module_sdk",
    "prebuilts/misc",
    "prebuilts/remoteexecution-client",
    "prebuilts/bazel",
    "prebuilts/devtools",
    "prebuilts/checkstyle",
    "prebuilts/clang-tools",
    "prebuilts/clang/host/darwin",
    "prebuilts/android-emulator",
    "prebuilts/emulator",
    "prebuilts/qemu-kernel",
    "prebuilts/kernel-build-tools",
    "prebuilts/lint",
    "prebuilts/tools",
    "prebuilts/gradle-plugin",
    "cts/",
    "test/",
    "platform_testing/",
    "developers/",
    "sdk/",
    "tools/test/",
    "tools/asuite/",
    "tools/acloud/",
    "external/qemu",
    "toolchain/",
)


def is_removed(path):
    p = path.strip("/")
    for keep in KEEP_PREFIXES:
        if p == keep.strip("/") or p.startswith(keep):
            return False
    for deny in DENY_PREFIXES:
        if p == deny.strip("/") or p.startswith(deny):
            return True
    return False


def parse_manifest_file(xml_path, projects, seen_files):
    xml_path = Path(xml_path)
    if xml_path in seen_files or not xml_path.exists():
        return
    seen_files.add(xml_path)
    try:
        root = ET.parse(xml_path).getroot()
    except ET.ParseError:
        return
    for el in root:
        if el.tag == "project":
            name = el.get("name")
            path = el.get("path") or name
            if name and path:
                projects[path] = name
        elif el.tag == "include":
            inc = el.get("name")
            if inc:
                parse_manifest_file(xml_path.parent / inc, projects,
                                    seen_files)
        elif el.tag == "remove-project":
            name = el.get("name")
            for path in [p for p, n in projects.items() if n == name]:
                del projects[path]


def collect_projects(tree):
    tree = Path(tree)
    projects = {}
    seen = set()
    manifests = tree / ".repo" / "manifests"
    if (manifests / "default.xml").exists():
        parse_manifest_file(manifests / "default.xml", projects, seen)
    local = tree / ".repo" / "local_manifests"
    if local.is_dir():
        for xml in sorted(local.glob("*.xml")):
            if xml.name == "zz-verde-minimal.xml":
                continue
            parse_manifest_file(xml, projects, seen)
    return projects


def main(argv):
    if len(argv) != 2:
        print("usage: minimal-manifest.py <tree> <report.txt>",
              file=sys.stderr)
        return 2
    tree = Path(argv[0])
    report = Path(argv[1])
    projects = collect_projects(tree)
    if not projects:
        print("ERROR minimal-manifest: no projects parsed; "
              "refusing to guess", file=sys.stderr)
        return 1
    removed = sorted(p for p in projects if is_removed(p))
    kept = sorted(p for p in projects if not is_removed(p))
    # v1.0.5: <remove-project> acts on the project NAME, and several
    # paths can share one name. Emit at most one element per name;
    # a duplicate aborts repo ("non-existent project"). A name with
    # both kept and removed paths must not be removed at all.
    paths_by_name = {}
    for path, name in projects.items():
        paths_by_name.setdefault(name, []).append(path)
    remove_names = {}   # name -> sorted removed paths it covers
    skip_mixed = {}     # name -> (kept paths, removed paths)
    for name, paths in paths_by_name.items():
        gone = sorted(p for p in paths if is_removed(p))
        stay = sorted(p for p in paths if not is_removed(p))
        if gone and stay:
            skip_mixed[name] = (stay, gone)
        elif gone:
            remove_names[name] = gone
    # Safety: the GSI core must survive, or the deny rules are wrong.
    for must in ("device/phh/treble", "vendor/lineage",
                 "vendor/hardware_overlay", "frameworks/base",
                 "build/make", "system/core"):
        if not any(k == must or k.startswith(must + "/") for k in kept):
            print(f"ERROR minimal-manifest: core project {must} "
                  "would be removed; refusing", file=sys.stderr)
            return 1
    out = tree / ".repo" / "local_manifests" / "zz-verde-minimal.xml"
    out.parent.mkdir(parents=True, exist_ok=True)
    lines = ['<?xml version="1.0" encoding="UTF-8"?>',
             "<!-- verde-gsi-build v1.0.5 minimal sync: projects a",
             "     Treble GSI systemimage never builds. Generated",
             "     from the resolved manifest; do not hand-edit.",
             "     One remove-project per NAME (paths can share a",
             "     name; duplicates abort repo), optional=true so",
             "     an already-removed name never aborts sync. -->",
             "<manifest>"]
    for name in sorted(remove_names):
        paths = ", ".join(remove_names[name])
        lines.append(f'  <remove-project name="{name}" '
                     f'optional="true"/>  <!-- {paths} -->')
    lines.append("</manifest>")
    out.write_text("\n".join(lines) + "\n")
    report.parent.mkdir(parents=True, exist_ok=True)
    report.write_text(
        f"minimal-manifest total={len(projects)} kept={len(kept)} "
        f"removed={len(removed)} remove_names={len(remove_names)} "
        f"skip_mixed={len(skip_mixed)}\n"
        + "".join(f"REMOVE {p} ({projects[p]})\n" for p in removed)
        + "".join(
            f"SKIP-MIXED {name} kept={','.join(stay)} "
            f"denied={','.join(gone)} (name shared; not removed)\n"
            for name, (stay, gone) in sorted(skip_mixed.items()))
        + "".join(f"KEEP {p}\n" for p in kept))
    print(f"minimal-manifest total={len(projects)} kept={len(kept)} "
          f"removed={len(removed)} remove_names={len(remove_names)} "
          f"skip_mixed={len(skip_mixed)} -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
