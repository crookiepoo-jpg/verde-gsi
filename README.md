# verde-gsi (build repo)

Public GitHub Actions build of a patch-current a64 LineageOS 23.2 GSI
for verde (HPPH88L). Manual workflow_dispatch only. Artifact only;
no device contact. Managed by verde-gsi-build: update this repo with
`verde-gsi-build update <repo-dir>`, commit, push, rerun workflow.

v1.0.2: partial/shallow sync, aggressive prune, disk guard,
ccache restored after sync+patch (v1.0.1 sync filled runner disk).
