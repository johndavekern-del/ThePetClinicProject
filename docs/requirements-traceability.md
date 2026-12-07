# Requirements Traceability

| # | Requirement | Implementation | Verification evidence | Status |
|---:|---|---|---|---|
| 1 | Dockerize the application | `docker/app/Dockerfile`, `app/` | Maven tests, image build, Trivy report | Scaffolded; live image pending |
| 2 | Development and production | Separate Terraform roots, VLANs, overlays, environments | Plans, rendered manifests, two clusters | Scaffolded; live pending |
| 3 | Tests | Maven unit tests, PostgreSQL Testcontainers, API/page tests | JUnit reports, pipeline `test:app` | Scaffolded; run locally |
| 4 | Kubernetes | k3s, Deployments, StatefulSet, Services, ConfigMap, Secrets, Ingress | Kubeconform, kube-linter, live rollout | Scaffolded; live pending |
| 5 | CI/CD | `.gitlab-ci.yml` pipeline | Pipeline evidence | Scaffolded; GitLab pending |
| 6 | Infrastructure as Code | Terraform Proxmox module and three roots; Ansible | `terraform validate`, plans, idempotent playbook | Scaffolded; Proxmox pending |
| 7 | Monitoring | kube-prometheus-stack, ServiceMonitors, dashboard, alerts | Prometheus targets, Grafana panels | Scaffolded; live pending |
| 8 | DevSecOps | Trivy, OWASP, Gitleaks, Sealed Secrets, HTTPS, RBAC, NetworkPolicy | Artifacts and live config | Scaffolded; live pending |
| 9 | Disaster recovery | restic backup, full logical restore, runbooks | Backup snapshot, restore transcript, measured RTO | Scaffolded; drill pending |
| 10 | Documentation | README, four SVGs, supporting docs, traceability | CI docs artifact | Implemented |
| 11 | Two-VPS automated showcase | Ubuntu controller/edge/off-site roles, two runner classes, evidence collector, screenshot register | Bootstrap recap, live verification, raw evidence | Scaffolded; live pending |

## ISA coverage

| ISA feature | Criteria | Primary evidence |
|---|---|---|
| F0 Cross-cutting | ISC-1 to ISC-4 | `validate.sh`, Terraform, role inspection |
| F1 Application baseline | ISC-5 to ISC-9 | Maven, Testcontainers, actuator config |
| F2 Container images | ISC-10 to ISC-14 | Docker build, Trivy, manifest scan |
| F3 Kubernetes contract | ISC-15 to ISC-23 | Kustomize output, kubeconform, kube-linter |
| F4 Overlays/bootstrap | ISC-24 to ISC-27 | Rendered overlays, secret contract |
| F5 Proxmox infrastructure | ISC-28 to ISC-32 | Terraform validate, plans, outputs |
| F6 k3s bootstrap | ISC-33 to ISC-37 | Ansible syntax/lint, host inspection |
| F7 GitLab delivery | ISC-38 to ISC-42 | Pipeline configuration and run |
| F8 Monitoring | ISC-43 to ISC-46 | ServiceMonitors, dashboard, alerts |
| F9 Backup/restore | ISC-47 to ISC-50 | CronJobs, restore script, runbooks |
| F10 Local/docs | ISC-51 to ISC-56 | Local harness and static checks |
| F11 Live acceptance | ISC-57 to ISC-62 | Live cluster, HTTPS, restore, rollback |
| F12 Two-VPS showcase | ISC-63 to ISC-70 | Controller, Proxmox, WireGuard, edge, off-site copy, evidence, runner routing, Cilium policy |

## Open live evidence

The repository cannot truthfully claim VM creation, GitLab execution, DNS, ACME issuance, production approval, off-site replication, or a restore drill without the external environment. Those remain open in `ISA.md` and `## Remaining Work`. The exact evidence required for each claim is in [the two-VPS showcase plan](two-vps-showcase-plan.md).
