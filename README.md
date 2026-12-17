# Library Books: a small service in production (CSS4003 DevOps 2)

A FastAPI service (from the course template) running on a two-node k3s cluster in Azure.

- App: http://20.240.254.210 · Grafana: http://20.240.254.210/grafana/ (user `admin`, password in Key Vault)
- Resource prefix `dv-yerassyl-amangeldi-5539`, network `10.187.0.0/16`, MySQL + ClickHouse
- Demo video: https://youtu.be/nhvichev5WE
- Report: [docs/REPORT.md](docs/REPORT.md)

## Architecture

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
  S --> BL[Blob Storage: backups, attachments]
  IN --> BL
  IN & S -->|Fluent Bit| LA[Log Analytics]
```

## Deploy from zero

Needs `az` (logged in), `terraform`, `gh`.

```bash
ops/bootstrap-state.sh                      # once: storage for Terraform state
echo 'subscription_id = "<id>"' > infra/terraform.tfvars
terraform -chdir=infra init
terraform -chdir=infra apply
ops/init-secrets.sh dv-yerassyl-5539-kv dv-yerassyl-amangeldi-5539-logs dv-yerassyl-amangeldi-5539-rg
```

Then set the GitHub variables `AZURE_CLIENT_ID` (`terraform output ci_client_id`), `AZURE_TENANT_ID`,
`AZURE_SUBSCRIPTION_ID`, `ACR_NAME`, and merge to `main`: the `cd` workflow builds and deploys.

## Release and rollback

- Release: push a tag `v*`, approve the `prod` environment in GitHub Actions.
- Rollback, on the server: `kubectl -n dv-yerassyl-amangeldi-5539 rollout undo deploy/dv-yerassyl-amangeldi-5539-app`
- Or run the `deploy` workflow with an older image tag.

## Operations

There is no SSH. Commands are run on the server with
`az vm run-command invoke -g dv-yerassyl-amangeldi-5539-rg -n dv-yerassyl-amangeldi-5539-server --command-id RunShellScript --scripts "<command>"`.

| Script | What it does |
|---|---|
| `ops/backup.sh` | dump MySQL to Blob Storage (systemd timer, 04:19 UTC; deleted after 7 days) |
| `ops/restore.sh [name]` | restore the latest (or named) backup |
| `ops/healthcheck.sh <url>` | check `/healthz` and `/readyz` |
| `ops/sync-secrets.sh` | Key Vault → Kubernetes Secret |
| `ops/rotate-password.sh` | apply a new `app_rw` password without downtime |

## Troubleshooting: the app is down

1. `ops/healthcheck.sh http://20.240.254.210` : which check fails?
2. `k3s kubectl get nodes` and `kubectl -n <ns> get pods` : is something not Ready?
3. `kubectl -n <ns> logs deploy/dv-yerassyl-amangeldi-5539-app` and `kubectl -n <ns> describe pod <pod>`
4. On the node: `journalctl -u k3s -n 50` (server) or `journalctl -u k3s-agent -n 50`, `ss -tlnp`
5. Bootstrap problems: `/var/log/bootstrap.log`

## Cost and teardown

About 6-7 USD per day (two B2s_v2 VMs, NAT gateway, public IPs, registry), paid from Azure for Students credit.
Remove everything with `terraform -chdir=infra destroy`.

## Local development

`cp .env.example .env && docker compose --profile mysql up --build`
