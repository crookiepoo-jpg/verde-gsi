# verde-gsi (build repo)

Public GitHub Actions build of a patch-current a64 LineageOS 23.2 GSI
for verde (HPPH88L). Manual workflow_dispatch only. Artifact only;
no device contact. Managed by verde-gsi-build: update this repo with
`verde-gsi-build update <repo-dir>`, commit, push, rerun workflow.

v1.0.6: patches pre-clone moved outside rom/ (repo sync owns
rom/LineageOS_gsi via treble_manifest; manual pre-clone collided:
unsupported checkout state). Stale pre-clone healed pre-sync.
v1.0.5: remove-project deduped by project name + optional=true
(shared names like LineageOS/android_device_qcom_sepolicy aborted
repo sync); mixed kept/denied names kept, reported SKIP-MIXED.
v1.0.4: minimal manifest (kernel/device/vendor/cts/huge prebuilts
removed, generated from resolved manifest) + chunked sync pruning
.repo objects per batch + earlier disk guard (117G sync filled disk).
v1.0.3: pipefail on every step, find-systemimage-or-fail in compile
and verify, artifact asserted before upload, upload
if-no-files-found: error (v1.0.2 run was green with no artifact).
v1.0.2: partial/shallow sync, aggressive prune, disk guard,
ccache restored after sync+patch (v1.0.1 sync filled runner disk).
