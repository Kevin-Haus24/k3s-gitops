# k3s-gitops

[Русская версия](README.ru.md)

[![app](https://github.com/Kevin-Haus24/k3s-gitops/actions/workflows/app.yml/badge.svg)](https://github.com/Kevin-Haus24/k3s-gitops/actions/workflows/app.yml)
[![infra](https://github.com/Kevin-Haus24/k3s-gitops/actions/workflows/infra.yml/badge.svg)](https://github.com/Kevin-Haus24/k3s-gitops/actions/workflows/infra.yml)

A highly available Kubernetes cluster in Yandex Cloud, built from nothing with one command, `make up`. After that, every `git push` reaches the cluster on its own.

The cluster runs a small application of mine: it checks a list of websites every minute, stores the results in PostgreSQL, shows a status page and sends a Telegram message when a site goes down.

![Grafana dashboard with site status, availability and response time](docs/images/grafana-sites.png)

## How it works

```mermaid
flowchart TD
    dev([git push]) --> repo[GitHub repository]
    repo --> ci[GitHub Actions<br/>build and test]
    ci -->|image| ghcr[GHCR]
    ci -->|new image tag| repo

    subgraph cluster[k3s: 3 masters, 2 workers]
        argo[Argo CD]
        traefik[Traefik<br/>Gateway API]
        web[web x2]
        checker[checker]
        db[(PostgreSQL x2<br/>CloudNativePG)]
        prom[Prometheus x2]
        am[Alertmanager x2]
        graf[Grafana]
    end

    repo -->|pulled by| argo
    argo -->|deploys| web
    ghcr -->|pulled by| web
    user([visitor]) -->|HTTPS| traefik --> web --> db
    checker --> db
    checker -->|metrics| prom --> am -->|alert| tg([Telegram])
    prom --> graf
```

1. **Terraform** creates the network, five virtual machines, firewall rules and DNS records, and issues the TLS certificate.
2. **Ansible** installs k3s, configures Traefik, passes the secrets and installs Argo CD.
3. **Argo CD** installs everything else from this repository and keeps the cluster in line with it.
4. **GitHub Actions** builds the image, tests it together with a real database, pushes it to GHCR and commits the new tag. It has no access to the cluster.

## What is inside

| Path | Contents |
|---|---|
| `terraform/bootstrap` | Service account and the bucket for the remote state |
| `terraform/infra` | Network, virtual machines, security groups, DNS |
| `terraform/cert` | TLS certificate, kept in its own state |
| `ansible` | k3s, Traefik, secrets, Argo CD |
| `argocd/apps` | What Argo CD installs: one file per application |
| `charts/status-page` | Helm chart of the application, its dashboard and alerts |
| `app` | The application: Python, FastAPI, PostgreSQL |

## Decisions and trade-offs

| Decision | Why | The price |
|---|---|---|
| Three masters in three zones | etcd keeps working after losing one of them | More machines than a single master |
| Preemptible machines | Much cheaper: about 9 RUB per hour for the whole cluster | The cloud may stop them at any time |
| Argo CD pulls from Git | CI needs no cluster credentials, manual changes are reverted | One more component to run |
| Two PostgreSQL instances on different workers | Losing one machine does not take both copies | Replication is asynchronous, so the last transactions may be lost |
| DNS-01 certificate issued by Terraform | HTTP-01 kept failing: some Let's Encrypt locations could not reach the servers. The certificate also survives rebuilding the cluster | Renewal means running `make cert`, and the private key is stored in the state |
| `validate` in CI instead of `plan` | `plan` would need cloud keys and the state in GitHub | I review the plan myself before every `apply` |
| The site list lives in Git | The page is public, and an open form would let anyone send requests from inside the cluster (SSRF) | Adding a site takes a commit |

## Measured results

Each number comes from a single run.

| What I measured | Result |
|---|---|
| From a commit to the new version in the cluster | 2 min 3 s |
| API requests while one of three masters was stopped | 720 of 720 succeeded |
| Metrics after removing duplicates that k3s reports twice | 290,000 → 160,000 series |

## Run it yourself

You need a Yandex Cloud account, a domain in Cloudflare, a Telegram bot, and on your computer: Terraform 1.17, Ansible, kubectl, `yc`, `jq`, `make` and an SSH key `~/.ssh/id_ed25519`.

**1. Fork the repository.** Replace `Kevin-Haus24/k3s-gitops` with your fork in `argocd/apps` and `ansible/roles/argocd/files/root.yaml`, and the image name in `charts/status-page/values.yaml` and `.github/workflows/app.yml`.

**2. Fill in the settings.** None of these files go to Git.

```bash
cp .env.example .env    # your domain and Telegram chat ID
```

Put the Cloudflare API token (Zone: Read, DNS: Edit) in `~/.cloudflare_token` and the bot token in `~/.telegram_token`.

**3. Create the bucket for the state.** This is done once.

```bash
cd terraform/bootstrap
echo "folder_id = \"$(yc config get folder-id)\"" > terraform.tfvars
export YC_TOKEN=$(yc iam create-token)
terraform init && terraform apply
cd ../..
```

**4. Start the cluster.** Terraform shows each plan and waits for `yes`.

```bash
make init
make up
```

| Command | What it does |
|---|---|
| `make plan` | Show what will change in the cloud |
| `make cert` | Issue or renew the certificate |
| `make status` | Show the cluster nodes |
| `make argocd` | Open the Argo CD panel |
| `make grafana` | Open Grafana |
| `make down` | Delete the machines, the network and the DNS records |

The status page opens at `https://k3s-status.<your domain>`.

## Alerts

![Telegram messages from the alert bot](docs/images/telegram-alerts.png)

- `SiteDown`: a site has not responded for two minutes.
- `CheckerDown`: the checker itself has stopped reporting for five minutes.

The bot also forwards the standard Kubernetes alerts from kube-prometheus-stack.

## Known limits

- The database has no backups yet.
- The API address is three DNS records without health checks. A production setup would have a load balancer there.
- Traffic to the site is also balanced by DNS only, so losing a worker can slow down some visitors.
