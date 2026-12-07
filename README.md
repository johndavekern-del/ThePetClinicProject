# Pet Clinic V1

Pet Clinic V1 is a Kubernetes-native delivery platform for the Spring PetClinic application on Proxmox VE. It uses Docker only for image builds, the dedicated GitLab runners, the Ubuntu automation controller, and the local k3d proof environment. Every deployed workload runs on k3s.

The showcase topology uses two VPSs: Proxmox hosts all seven VMs, while an Ubuntu VPS provides the Ansible controller, infrastructure runner, public HTTP/HTTPS edge, encrypted WireGuard path, and off-site restic target.

![Application architecture](docs/diagrams/application.svg)

## What this repository provides

- A pinned Spring PetClinic source tree under `app/`, with Maven tests and a PostgreSQL Testcontainers integration test.
- Multi-stage application and backup-tools images built from reviewed local source.
- Seven Terraform-managed Proxmox VMs: one operations runner and three VMs in both development and production.
- Ansible platform bootstrap for the Ubuntu controller, Proxmox pools/template, WireGuard, HAProxy edge, GitLab runners, hardened Debian nodes, two k3s clusters, Cilium CNI and NetworkPolicy enforcement, ingress-nginx, cert-manager, Sealed Secrets, Prometheus, Grafana, and Alertmanager.
- Kustomize base resources plus development, production, and local overlays.
- A GitLab pipeline with `infra` and `docker` runner routing, tests, image scans, dependency and secret scans, saved Terraform plans, immutable deployment images, rollout verification, and protected production approval.
- Encrypted restic backups with an optional off-site encrypted copy, a scheduled full logical restore validation, and documented disaster recovery and rollback procedures.
- A redacted evidence collector and an exact screenshot register for the live showcase.

## Architecture

The full drawing set is under `docs/diagrams/`:

- [Application components](docs/diagrams/application.svg)
- [CI/CD pipeline](docs/diagrams/pipeline.svg)
- [Proxmox infrastructure](docs/diagrams/infrastructure.svg)
- [Kubernetes placement](docs/diagrams/kubernetes.svg)

| Environment | Web node | Database node | Backup node |
|---|---|---|---|
| Development | k3s server, ingress, app, monitoring | k3s agent, PostgreSQL | k3s agent, rest-server |
| Production | k3s server, ingress, 2 app replicas, monitoring | k3s agent, PostgreSQL | k3s agent, rest-server |

Development uses VLAN 20 and `10.20.10.0/24`. Production uses VLAN 30 and `10.30.10.0/24`. The runner uses management VLAN 10. Addresses are examples and must be replaced before provisioning.

The Ubuntu controller reaches Proxmox and both private environments through WireGuard. Public HTTP and HTTPS enter HAProxy on Ubuntu; HAProxy routes HTTP by hostname and HTTPS by TLS SNI without terminating the cluster certificates. PostgreSQL, rest-server, Prometheus, Alertmanager, and the Proxmox API are never exposed directly to the internet.

## Repository layout

```text
app/                         Pinned PetClinic source and tests
docker/app/                  Application image
docker/backup-tools/         restic + PostgreSQL backup image
docker/ops/                  Dedicated runner VM Compose definition
k3d/                         Local three-node k3s configuration
k8s/base/                    Runtime-neutral Kubernetes resources
k8s/overlays/dev/            Development patches
k8s/overlays/prod/           Production patches
k8s/overlays/local/          Local harness patches
k8s/bootstrap/               Issuers and secret-sealing contract
k8s/cilium/                  Shared Cilium CNI and policy values
k8s/monitoring/              ServiceMonitors, alerts, dashboard, Pushgateway
terraform/modules/           Reusable Proxmox VM module
terraform/environments/      ops, dev, and prod roots
ansible/roles/               Controller, Proxmox, WireGuard, edge, runners, k3s, add-ons, monitoring
ansible/playbooks/           Platform bootstrap, verification, backup, restore
scripts/                     Validation, bootstrap, evidence, sealing, local harness
docs/                        Architecture, operations, showcase plan, and diagrams
.gitlab-ci.yml               Complete delivery pipeline
ISA.md                       Ideal state, criteria, and verification record
```

## Local proof

Requirements: Docker, k3d, kubectl, Helm, and OpenSSL.

```bash
bash scripts/local-up.sh
```

The harness creates a one-server/two-agent k3d cluster with flannel and kube-router disabled, installs pinned Cilium 1.20.5, builds and imports both images, creates ephemeral local Secrets, deploys the local overlay and Pushgateway, and exposes PetClinic at `http://localhost:8080`. It then proves a restic backup and a full logical restore. Evidence is written to `.harness/evidence/`.

```bash
bash scripts/local-ready.sh
bash scripts/local-down.sh
```

`local-down.sh` deletes only a cluster this harness created; it does not delete a pre-existing cluster.

## First infrastructure delivery

The complete live sequence, including screenshot timing, is in [the two-VPS showcase plan](docs/two-vps-showcase-plan.md).

1. Create the GitLab project, environments, protected variables, and the `infra` and `docker` runner authentication tokens.
2. Copy `ansible/inventories/example/platform.yml` to a protected path and place secrets in an encrypted Ansible variable file.
3. Clone the repository on the Ubuntu VPS and run `sudo bash scripts/bootstrap-platform.sh <platform.yml> <secrets.yml>`.
4. Create the least-privilege Proxmox API token printed by the Proxmox playbook and store it in GitLab.
5. Copy each `terraform.tfvars.example`, replace every placeholder, and keep real files outside Git.
6. Run the operations root, bootstrap VM101, and confirm both GitLab runners are online.
7. Run `plan:dev`, `apply:dev`, and `bootstrap:dev`; seal development credentials; then deploy development through GitLab.
8. Prove HTTPS, persistence, monitoring, backup, and restore.
9. Run `plan:prod`, `apply:prod`, and `bootstrap:prod`; seal production credentials; approve `deploy:prod`.

Detailed operations: [deployment guide](docs/deployment-guide.md).

## GitLab variables

Create protected and masked variables for:

- `TF_HTTP_USERNAME`, `TF_HTTP_PASSWORD`, `TF_VAR_proxmox_api_token`
- `TFVARS_OPS_FILE`, `TFVARS_DEV_FILE`, `TFVARS_PROD_FILE`
- `ANSIBLE_SSH_PRIVATE_KEY`, `KUBECONFIG_FILE`
- `PETCLINIC_DB_PASSWORD`, `PETCLINIC_DB_DSN`
- `PETCLINIC_RESTIC_PASSWORD`, `PETCLINIC_RESTIC_HTTP_PASSWORD`, `PETCLINIC_RESTIC_HTTP_USER`
- `PETCLINIC_RESTIC_OFFSITE_REPOSITORY`, `PETCLINIC_RESTIC_OFFSITE_PASSWORD`
- `GRAFANA_ADMIN_PASSWORD`, `GITLAB_REGISTRY_SERVER`, `GITLAB_REGISTRY_USERNAME`, `GITLAB_REGISTRY_PASSWORD`
- `PET_CLINIC_DEV_DOMAIN`, `PET_CLINIC_DEV_GRAFANA_DOMAIN`, `PET_CLINIC_DEV_URL`
- `PET_CLINIC_PROD_DOMAIN`, `PET_CLINIC_PROD_GRAFANA_DOMAIN`, `PET_CLINIC_PROD_URL`
- `PET_CLINIC_ACME_EMAIL`, `PET_CLINIC_ADMIN_CIDR`
- Optional: `PET_CLINIC_ALERT_WEBHOOK_URL`, `NVD_API_KEY`

Use environment scope `development/petclinic` or `production/petclinic` where values differ.

## Validation

```bash
bash scripts/validate.sh
bash scripts/check-isc.sh ISC-56
bash scripts/check-isc.sh ISC-63
bash scripts/check-isc.sh ISC-69
bash scripts/check-isc.sh ISC-70
terraform -chdir=terraform/environments/dev validate
kubectl kustomize k8s/overlays/prod
```

The pipeline additionally runs Maven tests, PostgreSQL integration tests, Trivy, OWASP Dependency-Check, Gitleaks, hadolint, kubeconform, kube-linter, Ansible lint, and yamllint.

## Operations

- [Architecture](docs/architecture.md)
- [Environments](docs/environments.md)
- [Deployment](docs/deployment-guide.md)
- [Two-VPS showcase plan and screenshot register](docs/two-vps-showcase-plan.md)
- [Testing](docs/testing.md)
- [Security](docs/security.md)
- [Monitoring](docs/monitoring.md)
- [Backup and restore](docs/backup-restore.md)
- [Disaster recovery](docs/disaster-recovery.md)
- [Rollback](docs/rollback.md)
- [Requirements traceability](docs/requirements-traceability.md)

## Known limitations

- One control-plane and one web node per environment are not highly available.
- Local-path persistent volumes are node-bound.
- The primary backup VM shares the Proxmox failure domain. The encrypted off-site copy on Ubuntu reduces data-loss risk but does not make the single Proxmox host highly available.
- Production deployment and live acceptance require Proxmox, GitLab, DNS, credentials, and approvals not present in this repository.
- Proxmox snapshots are not backups.

See [ISA.md](ISA.md) for the honest current status of every static and live criterion.
