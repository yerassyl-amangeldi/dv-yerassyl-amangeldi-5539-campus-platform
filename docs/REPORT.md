# CSS4003 Final Project Report

| | |
|---|---|
| Student | Yerassyl Amangeldi, S23068052 |
| Repository | https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform |
| Final commit / tag | tag `final` |
| Track | **Azure** (Azure for Students). The assignment lists AWS and GCP; see ADR 0005 |
| Demo video | https://youtu.be/nhvichev5WE |
| Live URL | http://20.240.254.210 |

## 0. My variant

| Field | My value | Where it is applied |
|---|---|---|
| theme | Library Books | `k8s/00-config.yaml` (APP_NAME), README |
| resource_prefix | dv-yerassyl-amangeldi-5539 | Terraform, k8s. Azure name limits: ACR `dvyerassylamangeldi5539acr`, storage `dvyerassyl5539st`, Key Vault `dv-yerassyl-5539-kv` |
| vpc_cidr | 10.187.0.0/16 | `infra/variables.tf`, section 4 |
| db_engine | mysql | `k8s/10-mysql.yaml` |
| clickhouse_required | yes | `k8s/20-clickhouse.yaml`, section 7 |
| cluster | k3s-2-nodes | `infra/compute.tf`, section 6 |
| logging_stack | cloud-logging-fluentbit | `k8s/40-fluent-bit.yaml` |
| password_min_length | 14 | MySQL validate_password, app, CI |
| password_require_symbol | no | same |
| hpa_cpu_target | 60 | `k8s/30-app.yaml` |
| alert_error_rate_pct | 5 | `k8s/50-monitors.yaml` |
| alert_p95_ms | 800 | `k8s/50-monitors.yaml` |
| backup_cron_utc | 19 4 * * * | systemd timer, `infra/cloud-init-server.sh.tftpl` |
| backup_retention_days | 7 | lifecycle rule, `infra/services.tf` |

## 1. Architecture

```mermaid
flowchart LR
  U[Users] -->|80| IN
  subgraph VNet 10.187.0.0/16
    subgraph Public 10.187.1.0/24
      IN[agent node: Traefik + app pods]
    end
    subgraph Private 10.187.2.0/24
      S[server node: app pods, MySQL, ClickHouse, Prometheus, Grafana]
    end
    IN --> S
  end
  GH[GitHub Actions] -->|OIDC| ACR[Container Registry]
  GH -->|az vm run-command| S
  KV[Key Vault] -->|managed identity| S
  S --> BL[Blob Storage]
  IN & S -->|Fluent Bit| LA[Log Analytics]
```

Users reach only the agent node in the public subnet (HTTP). The k3s server with the databases is in the private subnet without a public IP
and goes out through a NAT gateway. Both VMs use one managed identity to read the registry, Key Vault and Blob Storage. GitHub Actions
signs in with OIDC and deploys through the Azure VM agent, so there is no SSH and no kubeconfig outside the cluster.

## 2. Linux operations

Scripts: [ops/backup.sh](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/ops/backup.sh), [ops/restore.sh](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/ops/restore.sh), [ops/healthcheck.sh](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/ops/healthcheck.sh). Schedule: systemd timer `19 4 * * *` UTC.
VM bootstrap: [infra/cloud-init-server.sh.tftpl](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/infra/cloud-init-server.sh.tftpl), [infra/cloud-init-agent.sh.tftpl](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/infra/cloud-init-agent.sh.tftpl).
The script was run by hand for the restore test; the timer had not fired yet when this was written (see the NEXT column).

```text
== before
id	title
1	Clean Code
2	The Phoenix Project
backup uploaded: campus-20261217-183733.sql.gz
== delete all
COUNT(*)
0
restored from campus-20261217-183733.sql.gz
== after restore
id	title
1	Clean Code
2	The Phoenix Project
NEXT                        LEFT LAST PASSED UNIT                  ACTIVATES
Fri 2026-12-18 04:19:00 UTC   9h -         - platform-backup.timer platform-backup.service
```

## 3. Git workflow

- `main` is protected: PR required, 6 required checks, no force-push, also for admins.
- [Merged PRs](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/pulls?q=is%3Apr+is%3Amerged), each with an issue and conventional commits. All were merged within one day.
- [Releases](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/releases) v0.1.0, v0.2.0, v1.0.0 and [CHANGELOG.md](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/CHANGELOG.md).
- gitleaks on the full history:

```text
11:55PM INF 10 commits scanned.
11:55PM INF scanned ~98797 bytes (98.80 KB) in 88.7ms
11:55PM INF no leaks found
```

## 4. Cloud and network

```text
Name                                Prefix
----------------------------------  -------------
dv-yerassyl-amangeldi-5539-private  10.187.2.0/24
dv-yerassyl-amangeldi-5539-public   10.187.1.0/24
```

| Rule | Source | Port | Why |
|---|---|---|---|
| public NSG `web` | Internet | 80, 443 | the website (only HTTP is served) |
| private NSG defaults | VNet only | all | cluster traffic; Internet denied |
| SSH | nobody | 22 closed | `az vm run-command` is used instead |

Database not reachable from the internet (checked from a laptop):

```text
3306 closed/filtered from the internet
22 closed
6443 closed
```

No cloud keys on the VM, login is the managed identity:

```text
{
  "assignedIdentityInfo": "MSIClient-c5d1b09a-c80c-46fa-8d34-98fac284f31c",
  "name": "userAssignedIdentity",
  "type": "servicePrincipal"
}
ls: cannot access '/root/.aws': No such file or directory
ls: cannot access '/root/.azure/service_principal*': No such file or directory
0
```

## 5. Docker and registry

[Dockerfile](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/Dockerfile): multi-stage, non-root. Image about 119 MB (`crictl images`), runs as uid 10001.

```text
NAME                                STATUS   ROLES           AGE   VERSION        INTERNAL-IP   EXTERNAL-IP   OS-IMAGE  
dv-yerassyl-amangeldi-5539-agent    Ready    <none>          27m   v1.37.4+k3s1   10.187.1.10   <none>        Ubuntu 24.
dv-yerassyl-amangeldi-5539-server   Ready    control-plane   38m   v1.37.4+k3s1   10.187.2.10   <none>        Ubuntu 24.
deployment.apps/dv-yerassyl-amangeldi-5539-app
deployment.apps/dv-yerassyl-amangeldi-5539-grafana
deployment.apps/dv-yerassyl-amangeldi-5539-mon-kube-state-metrics
deployment.apps/dv-yerassyl-amangeldi-5539-operator
service/alertmanager-operated
service/dv-yerassyl-amangeldi-5539-alertmanager
service/dv-yerassyl-amangeldi-5539-app
service/dv-yerassyl-amangeldi-5539-clickhouse
service/dv-yerassyl-amangeldi-5539-grafana
service/dv-yerassyl-amangeldi-5539-mon-kube-state-metrics
service/dv-yerassyl-amangeldi-5539-mon-prometheus-node-exporter
service/dv-yerassyl-amangeldi-5539-mysql
service/dv-yerassyl-amangeldi-5539-operator
service/dv-yerassyl-amangeldi-5539-prometheus
service/prometheus-operated
ingress.networking.k8s.io/dv-yerassyl-amangeldi-5539-app
ingress.networking.k8s.io/dv-yerassyl-amangeldi-5539-grafana
horizontalpodautoscaler.autoscaling/dv-yerassyl-amangeldi-5539-app
persistentvolumeclaim/data-dv-yerassyl-amangeldi-5539-clickhouse-0
persistentvolumeclaim/data-dv-yerassyl-amangeldi-5539-mysql-0
uid=10001(app) gid=10001(app) groups=10001(app)
dvyerassylamangeldi5539acr.azurecr.io/campus-app         f86f9cd2fbd19aae4c26758563d034516c6ba25c   197f04ad451f2       119MB
```

Registry tags (git SHA; the semver tag is pushed by the release workflow):

```text
Result
----------------------------------------
cd80594fb70cf8036d97e8e5bdd435fdc2c673c8
f86f9cd2fbd19aae4c26758563d034516c6ba25c
```

Release `v1.0.0` (tag release run, approved in environment `prod`):
[run 50134615201](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/actions/runs/50134615201) succeeded.

Registry tags after the release:

```text
Result
----------------------------------------
329817242dd6a95047cbefdbae058f2208e1a450
cd80594fb70cf8036d97e8e5bdd435fdc2c673c8
f86f9cd2fbd19aae4c26758563d034516c6ba25c
v1.0.0
```

## 6. Orchestration

Manifests: https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/tree/final/k8s. Two replicas, requests/limits, liveness `/healthz`, readiness `/readyz` ([k8s/30-app.yaml](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/k8s/30-app.yaml)).

HPA at 60% under load (2 to 6 replicas):

```text
ab -t 150 -c 40 http://20.240.254.210/api/items
Time taken for tests:   150.013 seconds
Complete requests:      21000
Failed requests:        0
Requests per second:    139.99 [#/sec] (mean)
```

```text
NAME                             REFERENCE                                   TARGETS        MINPODS   MAXPODS   REPLICAS   AGE
dv-yerassyl-amangeldi-5539-app   Deployment/dv-yerassyl-amangeldi-5539-app   cpu: 81%/60%   2         6         6          7m40s
dv-yerassyl-amangeldi-5539-app-77d487c8d-8gln4   1/1   Running   3 (6m35s ago)   7m40s   10.42.1.7    dv-yerassyl-amangeldi-5539-agent    <none>   <no
dv-yerassyl-amangeldi-5539-app-77d487c8d-dvrrm   1/1   Running   0               54s     10.42.1.10   dv-yerassyl-amangeldi-5539-agent    <none>   <no
dv-yerassyl-amangeldi-5539-app-77d487c8d-g2fz9   1/1   Running   0               69s     10.42.1.9    dv-yerassyl-amangeldi-5539-agent    <none>   <no
dv-yerassyl-amangeldi-5539-app-77d487c8d-gzfnt   1/1   Running   0               69s     10.42.0.19   dv-yerassyl-amangeldi-5539-server   <none>   <no
dv-yerassyl-amangeldi-5539-app-77d487c8d-pxcl8   1/1   Running   3 (6m23s ago)   7m40s   10.42.0.15   dv-yerassyl-amangeldi-5539-server   <none>   <no
dv-yerassyl-amangeldi-5539-app-77d487c8d-vn289   1/1   Running   0               54s     10.42.0.20   dv-yerassyl-amangeldi-5539-server   <none>   <no
```

Node failure drill (drain of the agent; the database node is not drained):

```text
== before
POD                                              NODE
dv-yerassyl-amangeldi-5539-app-77d487c8d-8gln4   dv-yerassyl-amangeldi-5539-agent
dv-yerassyl-amangeldi-5539-app-77d487c8d-dvrrm   dv-yerassyl-amangeldi-5539-agent
dv-yerassyl-amangeldi-5539-app-77d487c8d-g2fz9   dv-yerassyl-amangeldi-5539-agent
dv-yerassyl-amangeldi-5539-app-77d487c8d-gzfnt   dv-yerassyl-amangeldi-5539-server
dv-yerassyl-amangeldi-5539-app-77d487c8d-pxcl8   dv-yerassyl-amangeldi-5539-server
dv-yerassyl-amangeldi-5539-app-77d487c8d-vn289   dv-yerassyl-amangeldi-5539-server
node/dv-yerassyl-amangeldi-5539-agent cordoned
node/dv-yerassyl-amangeldi-5539-agent drained
Waiting for deployment "dv-yerassyl-amangeldi-5539-app" rollout to finish: 4 of 6 updated replicas are available...
Waiting for deployment "dv-yerassyl-amangeldi-5539-app" rollout to finish: 5 of 6 updated replicas are available...
deployment "dv-yerassyl-amangeldi-5539-app" successfully rolled out
NAME                                STATUS                     ROLES           AGE   VERSION
dv-yerassyl-amangeldi-5539-agent    Ready,SchedulingDisabled   <none>          15m   v1.37.4+k3s1
dv-yerassyl-amangeldi-5539-server   Ready                      control-plane   25m   v1.37.4+k3s1
== after drain
POD                                              NODE
dv-yerassyl-amangeldi-5539-app-77d487c8d-gzfnt   dv-yerassyl-amangeldi-5539-server
dv-yerassyl-amangeldi-5539-app-77d487c8d-mlvjl   dv-yerassyl-amangeldi-5539-server
dv-yerassyl-amangeldi-5539-app-77d487c8d-pxcl8   dv-yerassyl-amangeldi-5539-server
dv-yerassyl-amangeldi-5539-app-77d487c8d-rpb24   dv-yerassyl-amangeldi-5539-server
dv-yerassyl-amangeldi-5539-app-77d487c8d-vh88r   dv-yerassyl-amangeldi-5539-server
dv-yerassyl-amangeldi-5539-app-77d487c8d-vn289   dv-yerassyl-amangeldi-5539-server
node/dv-yerassyl-amangeldi-5539-agent uncordoned
```

```text
requests ok=47 failed=0
```

Rolling update (new image through the pipeline) and rollback:

```text
during rolling update: requests ok=198 failed=0
```

```text
== current
dvyerassylamangeldi5539acr.azurecr.io/campus-app:cd80594fb70cf8036d97e8e5bdd435fdc2c673c8
deployment.apps/dv-yerassyl-amangeldi-5539-app rolled back
deployment "dv-yerassyl-amangeldi-5539-app" successfully rolled out
== after rollback
dvyerassylamangeldi5539acr.azurecr.io/campus-app:f86f9cd2fbd19aae4c26758563d034516c6ba25c
{"ready":true,"checks":{"db":true,"storage":true}}
deployment.apps/dv-yerassyl-amangeldi-5539-app rolled back
deployment "dv-yerassyl-amangeldi-5539-app" successfully rolled out
== restored
dvyerassylamangeldi5539acr.azurecr.io/campus-app:cd80594fb70cf8036d97e8e5bdd435fdc2c673c8
```

## 7. Database

MySQL 8.4.6 in a StatefulSet with a PVC on the private node. Roles: [k8s/10-mysql.yaml](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/k8s/10-mysql.yaml).
`app_rw` has only DML on `items`, `app_ro` only SELECT. The table is created by the init script, so the app needs no DDL rights.

```text
== grants
Grants for app_rw@%
GRANT USAGE ON *.* TO `app_rw`@`%`
GRANT SELECT, INSERT, UPDATE, DELETE ON `campus`.`items` TO `app_rw`@`%`
Grants for app_ro@%
GRANT USAGE ON *.* TO `app_ro`@`%`
GRANT SELECT ON `campus`.* TO `app_ro`@`%`
== app_ro INSERT
ERROR 1142 (42000) at line 1: INSERT command denied to user 'app_ro'@'localhost' for table 'items'
command terminated with exit code 1
== app_rw DROP
ERROR 1142 (42000) at line 1: DROP command denied to user 'app_rw'@'localhost' for table 'items'
command terminated with exit code 1
```

Password policy in the database (14 characters, symbol not required):

```text
ERROR 1819 (HY000) at line 2: Your password does not satisfy the current policy requirements
Variable_name	Value
validate_password.changed_characters_percentage	0
validate_password.check_user_name	ON
validate_password.dictionary_file	
validate_password.length	14
validate_password.mixed_case_count	1
validate_password.number_count	1
validate_password.policy	MEDIUM
validate_password.special_char_count	0
command terminated with exit code 1
```

Through the app endpoint:

```text
{"ok":false,"min_length":14,"require_symbol":false,"rules":{"min_length":false,"has_upper":true,"has_lower":true,"has_digit":true,"has_symbol":false,"not_common":true}}
```

Backups in Blob Storage; lifecycle rule deletes them after 7 days ([infra/services.tf](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/infra/services.tf)). Restore test is in section 2.

```text
Name                           Bytes
-----------------------------  -------
campus-20261217-183733.sql.gz  893
```

ClickHouse events (also a panel in the Grafana dashboard):

```text
attach	1
create	2
```

## 8. Secret management

Azure Key Vault (names only):

```text
clickhouse-password
db-admin-password
db-app-ro-password
db-app-rw-password
db-exporter-password
grafana-password
log-workspace-key
mysql-root-password
secret-key
```

[ops/sync-secrets.sh](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/ops/sync-secrets.sh) copies them into a Kubernetes Secret; the app reads files. Terraform creates placeholders only.
Rotation of the `app_rw` password with [ops/rotate-password.sh](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/ops/rotate-password.sh):

```text
Waiting for deployment "dv-yerassyl-amangeldi-5539-app" rollout to finish: 5 out of 6 new replicas have been updated...
Waiting for deployment "dv-yerassyl-amangeldi-5539-app" rollout to finish: 1 old replicas are pending termination...
Waiting for deployment "dv-yerassyl-amangeldi-5539-app" rollout to finish: 1 old replicas are pending termination...
Waiting for deployment "dv-yerassyl-amangeldi-5539-app" rollout to finish: 1 old replicas are pending termination...
deployment "dv-yerassyl-amangeldi-5539-app" successfully rolled out
{"ready":true,"checks":{"db":true,"storage":true}}
```

## 9. Security checks

All run in [.github/workflows/ci.yml](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/.github/workflows/ci.yml) and are required for merge.

| Gate | Tool | Blocking |
|---|---|---|
| Secrets | gitleaks | yes |
| Image | Trivy, HIGH and CRITICAL with a fix available | yes |
| Dependencies | pip-audit | yes |
| IaC and manifests | trivy config | yes |
| Password policy | `ops/check-password-policy.sh` | yes |

Blocked PR: [PR 6](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/pull/6) failed `iac-scan`; fixed by documenting accepted findings with reasons in [.trivyignore.yaml](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/.trivyignore.yaml).

## 10. Monitoring

kube-prometheus-stack; dashboard [monitoring/dashboard.json](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/monitoring/dashboard.json); rules [k8s/50-monitors.yaml](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/blob/final/k8s/50-monitors.yaml)
(5xx above 5%, p95 above 800 ms, database down, pod restarts).

```text
1 apiserver	up
      1 coredns	up
      2 dv-yerassyl-amangeldi-5539-alertmanager	up
      2 dv-yerassyl-amangeldi-5539-app	up
      1 dv-yerassyl-amangeldi-5539-grafana	up
      1 dv-yerassyl-amangeldi-5539-mysql	up
      1 dv-yerassyl-amangeldi-5539-operator	up
      2 dv-yerassyl-amangeldi-5539-prometheus	up
      1 kube-state-metrics	up
      6 kubelet	up
      2 node-exporter	up
```

Alert fired on purpose by scaling MySQL to 0:

```text
statefulset.apps/dv-yerassyl-amangeldi-5539-mysql scaled
DatabaseDown	firing	2026-12-17T18:51:01.082467803Z
statefulset.apps/dv-yerassyl-amangeldi-5539-mysql scaled
Waiting for 1 pods to be ready...
partitioned roll out complete: 1 new pods have been updated...
```

## 11. Logging

Fluent Bit to Azure Log Analytics, retention 30 days (service minimum, enough for the course). One request followed by `request_id`:

```text
query: PodLogs_CL | where request_id_s == "demo-trace-5539" | project TimeGenerated, kubernetes_pod_name_s, method_s, path_s, status_d, duration_ms_d
TableName      TimeGenerated                 Duration_ms_d    Kubernetes_pod_name_s                            Method_s    Path_s      Status_d
-------------  ----------------------------  ---------------  -----------------------------------------------  ----------  ----------  ----------
PrimaryResult  2026-12-17T18:47:46.8832061Z  3                dv-yerassyl-amangeldi-5539-app-77b47bddf6-5w8p7  GET         /api/items  200
```

## 12. CI/CD

- [Workflow runs](https://github.com/yerassyl-amangeldi/dv-yerassyl-amangeldi-5539-campus-platform/actions): `ci` on PRs, `cd` on main (build, push with SHA, deploy), `release` on `v*` with approval in environment `prod`.
- Rollback: `kubectl rollout undo` (section 6) or the `deploy` workflow with an older tag.
- Cloud login: OIDC federated credential, no secrets stored in GitHub.

## 13. Infrastructure as code

Terraform in `infra/` (network, VMs, registry, storage with lifecycle, firewall, Key Vault, identities). State is in Azure Blob Storage, not in git.

```text
No changes. Your infrastructure matches the configuration.
```

Destroy and apply from zero: **not done yet** (the platform is kept running for the defence).

## 14. Decisions

| # | Decision | Alternatives | Why |
|---|---|---|---|
| 0001 | k3s on two VMs | AKS, one VM | variant, cost, node drill |
| 0002 | Fluent Bit to Log Analytics | Loki, Logs Ingestion API | variant; no app registration. Limitation: legacy API with shared key |
| 0003 | sync script for secrets | External Secrets Operator | fewer components |
| 0004 | mysqldump + systemd timer | CronJob, disk snapshot | simple, restore tested |
| 0005 | Azure | AWS, GCP | available student credit |

## 15. Cost and teardown

Estimate from list prices (not a calculator export): two B2s_v2 VMs, NAT gateway, two public IPs, disks and a Basic registry are
about 6-7 USD per day, about 200 USD per month, paid from student credit. Teardown (`terraform destroy`) is planned after the defence.

## 16. Reflection

- Hardest: the agent VM first failed with "allocation failed" (no capacity in the region); a later retry succeeded.
- Next: HTTPS, the Logs Ingestion API instead of the shared key, External Secrets Operator, more than one server node.
