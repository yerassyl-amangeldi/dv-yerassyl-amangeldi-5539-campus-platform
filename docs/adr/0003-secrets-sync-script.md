# 0003. Secrets reach pods through a sync script

**Decision:** `ops/sync-secrets.sh` reads Key Vault with the VM's managed identity and writes one Kubernetes Secret; the app reads files (`*_FILE`).

**Alternatives:** External Secrets Operator (automatic, but one more component to run and explain).

**Why:** a few lines that are easy to check. Rotation is a manual, one-command step (`ops/rotate-password.sh`).
