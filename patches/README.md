# Patches

No binary patches are vendored here.

1. TrebleDroid compatibility patches come from
   MisterZtr/LineageOS_gsi at the pinned commit in the workflow
   (`7bf212f449d1aa253ebc97b1ab3c4924be88effa`, branch lineage-23.2),
   applied by its own `patches/apply-patches.sh`.
2. The only local change is generated at build time by
   `scripts/add-a64-target.sh`: clone the arm64 bvN4 product makefile
   to `lineage_a64_bvN4.mk` (a64 = ARM32 + 64-bit binder, ext4,
   vanilla, no SU) and register it in AndroidProducts.mk.
3. Legacy-kernel BPF fallback for verde's 4.19 kernel is checked,
   not invented: build.sh greps the patched tree and reports
   present/not-found in the job summary and build-info.json.
   Not-found means the Android 16 QPR2 guest may not boot;
   DSU discard is the rollback. Do not spoof the security patch
   or kernel version to force it.
