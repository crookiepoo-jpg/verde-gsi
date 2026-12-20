# verde-gsi (build repo)

Free GitHub Actions build of a patch-current **a64** LineageOS 23.2
GSI for verde (HPPH88L, MT6739, kernel 4.19, A/B, Treble, VNDK 31).

- This repo must be **public**: free Actions minutes + large disk.
- Run manually: Actions > **Build verde a64 GSI** > Run workflow.
  No push/schedule triggers, by design (token-cheap, manual-only).
- Output artifact `verde-a64-gsi`: ext4 vanilla no-SU system image
  (.xz), SHA256SUMS.txt, build-info.json. Unsigned.
- Failure artifact `verde-a64-gsi-failure-log`: 200-line log tail.
- First run may hit the 6-hour/disk limit; rerun reuses ccache.
- Artifact only. No unlock/flash in this repo. DSU guest test only,
  through verde-lineage gates; locked bootloader may refuse an
  unsigned guest, and QPR2 BPF on kernel 4.19 is reported, not hidden.

Sources: LineageOS/android lineage-23.2, MisterZtr/treble_manifest,
MisterZtr/LineageOS_gsi pinned commit, TrebleDroid device_phh_treble.
