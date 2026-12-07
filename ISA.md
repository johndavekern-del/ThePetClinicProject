---
name: "Pet Clinic V1"
task: "Build the PetClinic Proxmox k3s delivery platform"
slug: 20261202-111251_pet-clinic-v1-platform
project: Pet Clinic V1
phase: climbing
progress: 8/70
started: 2026-12-02T11:12:51+01:00
updated: 2026-12-07T23:53:21+01:00
principal_stated_goal: "plan me the project in a step by step guide to finish the work. The expectations likes everything automated with a proxmox ve and ansible playbooks to showcase the buildup on a vps server the proxmox and deploy the servers needed for this project on a other VPS running ubuntu and tell me exactly when and of what i should take screenshots to demonstrate my work ... the showcase is the most important part"
principal_stated_goal_source: prompt
principal_stated_goal_signal: 2
principal_stated_goal_locked: 2026-12-06T00:00:00+01:00
context_sufficient: true
interview_invoked: false
absence_review: "skipped — Cline exposes no fresh-context subagent dispatch; self-review recorded in Decisions"
---

## Ideal State

### L3 · One sentence

Pet Clinic V1 is a reproducible GitLab-delivered platform where Docker images are built and scanned once, Terraform and Ansible create seven isolated Proxmox VMs, and two three-node k3s clusters run PetClinic with evidenced security, monitoring, backup, recovery, and documentation.

### L2 · Summary

Pet Clinic V1 gives its operator one auditable path from commit to a healthy development or approved production environment, without hand-built servers or competing deployment systems.

- A developer gets automatic development delivery from an immutable, tested image and a production promotion that cannot bypass review.
- An operator gets reproducible Proxmox infrastructure, three-node k3s clusters, protected credentials, HTTPS, live dashboards, and actionable alerts.
- The Ubuntu VPS gives the operator one private automation path, a public edge, and an encrypted off-site backup target without exposing private services.
- A reviewer gets requirement traceability, four architecture drawings, security evidence, a screenshot register, and a restore-and-rollback record.
- The platform refuses Docker Compose workloads on k3s nodes, mutable deployment tags, public data services, plaintext secrets, and undocumented manual changes.

### L1 · Full articulation

Pet Clinic V1 replaces the existing mix of Docker Compose templates and Caddy with one Kubernetes-native delivery model. Docker remains valuable, but only where it belongs: a multi-stage application image built from the repository's pinned PetClinic source, a small backup-tools image, a dedicated GitLab runner, and the local k3d proof environment. The six workload VMs use k3s and containerd, never a Docker daemon. One workflow exists for workloads, and it is Kubernetes.

The operator manages all servers from Proxmox, Terraform, Ansible, GitLab, kubectl, and Grafana. Terraform owns seven VMs: one operations runner and three VMs in each isolated environment. Each environment uses a separate VLAN, Terraform state, cluster, credentials, DNS namespace, and TLS policy. The web VM is the k3s server and ingress node, the database VM is a labelled worker hosting PostgreSQL, and the backup VM is a worker hosting the encrypted restic repository and backup jobs. The topology preserves component separation while accepting the documented limitation that a single control-plane and a single web node are not highly available.

A separate Ubuntu VPS keeps control and virtualization apart. It runs the pinned Terraform and Ansible toolchain, the `infra` GitLab runner, HAProxy as the public edge, a WireGuard hub to the Proxmox private networks, and an encrypted off-site restic repository. HAProxy routes HTTP by Host and HTTPS by TLS SNI without terminating cluster certificates. VM101 remains the privileged Docker build/test runner. The two VPSs are joined only by peer-restricted WireGuard, and the screenshot-led evidence register records each demonstrated claim.

The software path is equally explicit. PetClinic source is vendored at a pinned commit and tested with Maven, including PostgreSQL integration coverage. Micrometer exposes Prometheus metrics and actuator supplies startup, readiness, and liveness signals. Application and backup images run as non-root with restrictive runtime settings, are tagged by commit SHA, scanned by Trivy, and stored in GitLab. Kustomize overlays configure the development and production environments without duplicating the base resources. Sealed Secrets make encrypted credentials committable, cert-manager and ingress-nginx provide HTTPS, and only the web VM exposes ports 80 and 443.

Development deploys automatically after validation, tests, scans, image publication, and rollout checks. Production requires a protected environment and explicit approval, and it deploys the exact image identity tested by the pipeline. Prometheus scrapes the application, PostgreSQL, nodes, and backup freshness. Grafana presents application, JVM, pod, database, storage, certificate, and backup health. Alerts cover unavailability, crash loops, node failure, storage pressure, certificate expiry, and stale backups.

Backup is not a checkbox. A daily CronJob creates a PostgreSQL custom-format dump, verifies it is non-empty, encrypts and uploads it to restic with defined retention, and reports freshness. A scheduled restore Job proves the archive is readable, and the runbook requires a full logical restore into disposable PostgreSQL before production acceptance. Recovery material includes the Sealed Secrets key, restic credentials, cluster bootstrap inputs, and the exact IaC and image revisions. Application rollback uses a prior immutable image and checks database compatibility. Full Proxmox-host loss is explicitly not solved by a backup VM in the same failure domain; an approved external encrypted copy remains a production prerequisite or recorded exception.

The result is intended to feel calm and legible to the operator. A commit produces a traceable pipeline, each environment is visibly separate, a failed gate names what stopped it, and every operational claim points to a command, report, dashboard, or drill. Documentation mirrors the running system: application components, CI/CD, Proxmox infrastructure, and Kubernetes placement are drawn and versioned, while stale Compose and Caddy instructions are removed. No live success is claimed until the relevant live criterion has tool evidence.

## Problem

The current scaffold proves useful Terraform, Ansible hardening, image packaging, monitoring, and backup ideas, but it deploys workloads with Docker Compose and exposes them through Caddy. The approved requirements make Kubernetes mandatory. Keeping Compose beside k3s creates two deployment paths, divergent configuration, and unclear operational ownership. The current image also downloads unpinned build input during its build, skips the upstream test suite, and cannot expose the required Prometheus metrics. The workspace selected for delivery, `Pet Clinic V1`, is empty apart from editor settings.

## Vision

The operator can point at one reviewable plan, provision seven clean Proxmox VMs, bootstrap two k3s clusters, and watch a tested commit travel through GitLab into development without manually copying files. Production promotion feels deliberate, not fragile. When a component fails, Grafana and alerts say what broke; when data is lost, the restore runbook produces a working PetClinic database and reports how long it took; when a reviewer asks how a requirement is met, a diagram and a traceability row answer immediately.

## Out of Scope

- Highly available control planes, multi-site active-active operation, or a production SLA.
- Self-hosted GitLab installation; GitLab and its registry are external inputs.
- Public exposure of PostgreSQL, rest-server, Prometheus, or Alertmanager.
- Application source rewrites beyond the pinned PetClinic code and the small configuration/dependency changes needed for testing and metrics.
- A managed cloud database, managed Kubernetes service, or replacement for Proxmox.
- Automated off-site object storage provisioning; the credential and target remain deployment inputs.
- Live VM creation, DNS changes, certificate issuance, or production promotion without the required credentials and approvals.

## Principles

- One runtime path beats convenient exceptions. Kubernetes is the only workload deployment mechanism.
- Reproducibility beats cleverness. Source, images, VM definitions, roles, charts, and dependencies are pinned.
- Evidence beats assertion. A live claim needs live tool output; a static scaffold claim needs a static check.
- Isolation is structural. Development and production share patterns, never state or credentials.
- Secrets are injected and encrypted, never rendered into repository files.
- Recovery is designed with the backup, not after it.
- Operational simplicity matters: only the web VM is publicly reachable, and the fewest services necessary receive host ports.

## Constraints

- k3s, Kubernetes manifests, Kustomize, ingress-nginx, cert-manager, GitLab CI/CD, Terraform, and Ansible are mandatory.
- Docker is limited to local development, k3d, image builds, and the dedicated runner VM.
- Terraform provisions one operations VM and three VMs per environment on Proxmox.
- A separate Ubuntu VPS hosts the automation controller, `infra` runner, HAProxy edge, WireGuard hub, and off-site rest-server.
- All controller-to-Proxmox and controller-to-cluster traffic uses peer-restricted WireGuard; private services are never publicly exposed.
- The web VM hosts the single k3s server, ingress-nginx, application pods, and monitoring.
- The database VM runs PostgreSQL on local-path storage; the backup VM runs rest-server.
- ingress-nginx uses host networking or fixed host ports on the web VM because k3s ServiceLB is disabled.
- All deployable images use immutable commit-SHA identities; `latest` is never deployed.
- Database and backup credentials are supplied through protected GitLab variables and SealedSecrets.
- Production deployment requires a protected GitLab environment and manual approval.
- No live infrastructure claim may close without evidence from the actual target.

## Features

### F0 · Cross-cutting

Why: The platform stays trustworthy only if it has one runtime, one security boundary, and no accidental secrets.

- [ ] ISC-1: The active deployment path is Kubernetes only; repository files contain no application, PostgreSQL, monitoring, or backup Compose deployment.
- [ ] ISC-2: Terraform defines exactly seven VMs: operations, development web/database/backup, and production web/database/backup.
- [ ] ISC-3: Anti: committed files contain no plaintext database, registry, restic, Grafana, Proxmox, or GitLab credential.
- [ ] ISC-4: Anti: active k3s workload roles never install Docker.

### F1 · Application baseline

Why: Kubernetes can only deploy an application whose source, tests, health, and metrics are reproducible.

Reach: `http://localhost:8080` → navigation "Owners" ; `http://localhost:8080/actuator/health` → JSON status

- [ ] ISC-5: The exact pinned Spring PetClinic source is vendored under `app/` and its revision is recorded.
- [ ] ISC-6: The upstream Maven unit test suite executes and passes.
- [ ] ISC-7: PostgreSQL integration coverage exists and is wired to Maven verification.
- [ ] ISC-8: The application exposes health, info, and Prometheus actuator endpoints with Kubernetes probes enabled.
- [ ] ISC-9: Application database configuration comes from runtime environment variables rather than committed credentials.

### F2 · Container images

Why: The artifact that reaches Kubernetes must be built from reviewed local source and constrained at runtime.

- [ ] ISC-10: The application Dockerfile copies the local `app/` tree and performs no remote source download.
- [ ] ISC-11: The application image runs as UID/GID 10001 with a read-only root filesystem contract, dropped capabilities, and a health check.
- [ ] ISC-12: The backup-tools image provides restic, PostgreSQL client tools, and curl under a non-root runtime user.
- [ ] ISC-13: Both custom images build successfully and pass a HIGH/CRITICAL Trivy gate.
- [ ] ISC-14: Anti: Kubernetes manifests never deploy `latest` or another mutable application/backup image tag.

### F3 · Kubernetes workload contract

Why: The base manifests must make the application secure, observable, recoverable, and portable without environment-specific duplication.

- [ ] ISC-15: Base resources include namespace, application Deployment, Service, ConfigMap, ServiceAccount, Role, and RoleBinding.
- [ ] ISC-16: PostgreSQL is a StatefulSet backed by a PersistentVolumeClaim and reached through a ClusterIP Service.
- [ ] ISC-17: Application pods define startup/readiness/liveness probes, resource requests and limits, non-root seccomp, read-only root, and dropped capabilities.
- [ ] ISC-18: The application ServiceAccount does not automount a token and its Role has no wildcard verbs or resources.
- [ ] ISC-19: NetworkPolicies restrict application-to-database, backup-to-database, monitoring, and DNS flows.
- [ ] ISC-20: ingress-nginx is pinned to the web node with host ports 80/443, and Ingress resources request TLS certificates.
- [ ] ISC-21: Environment-specific secrets are documented as SealedSecret resources generated from cluster certificates.
- [ ] ISC-22: rest-server, backup CronJob, restore Job, Pushgateway freshness reporting, and PostgreSQL exporter resources exist.
- [ ] ISC-23: Anti: PostgreSQL, rest-server, Prometheus, Grafana, and Alertmanager have no NodePort or public LoadBalancer service.

### F4 · Environment overlays and bootstrap

Why: Development and production must differ only through explicit, reviewable patches.

- [ ] ISC-24: Dev and prod overlays set environment image identities, replicas, PVC sizes, domains, issues, and resource sizing.
- [ ] ISC-25: Both overlays render successfully with `kubectl kustomize`.
- [ ] ISC-26: Rendered manifests pass kubeconform schema validation and kube-linter checks.
- [ ] ISC-27: Bootstrap assets define namespaces, cert-manager issuers, Sealed Secrets, and the secret-sealing procedure.

### F5 · Proxmox infrastructure

Why: Every server exists as reviewable code and no operator needs to hand-build a VM.

- [ ] ISC-28: Reusable Terraform module, operations root, development root, and production root exist.
- [ ] ISC-29: Dev and prod roots each define web, database, and backup VMs with workload labels and fixed private addresses.
- [ ] ISC-30: Terraform formatting and provider validation succeed for every root.
- [ ] ISC-31: Terraform state uses a remote HTTP backend and contains no credentials.
- [ ] ISC-32: Terraform outputs provide Ansible inventory, VM addresses, and the k3s control-plane endpoint.

### F6 · k3s bootstrap and host hardening

Why: Ansible turns clean VMs into a labelled cluster with a minimal exposed surface.

- [ ] ISC-33: Ansible provides common, k3s_server, k3s_agent, k3s_addons, and monitoring roles.
- [ ] ISC-34: The active site play installs k3s rather than Docker Compose workloads.
- [ ] ISC-35: Firewall rules expose only SSH, Kubernetes control, node-to-node Cilium VXLAN and health probes, and web 80/443.
- [ ] ISC-36: Playbooks and roles pass Ansible syntax and lint checks.
- [ ] ISC-37: k3s server flags disable Traefik and ServiceLB, while ingress-nginx receives a web-node placement and host-network configuration.

### F7 · GitLab delivery

Why: Delivery must be automatic where safe, deliberate where risky, and traceable to one tested image.

- [ ] ISC-38: The pipeline defines validation, test, build, security, infrastructure, deploy, verify, and documentation stages.
- [ ] ISC-39: Feature branches never deploy, `dev` deploys development automatically, and production requires a protected manual job.
- [ ] ISC-40: Deployment uses the commit-SHA image, consumes a reviewed Terraform plan, and verifies rollout and health.
- [ ] ISC-41: CI runs image scanning, dependency scanning, configuration scanning, secret scanning, Dockerfile lint, and Kubernetes validation.
- [ ] ISC-42: CI uses managed SSH host verification and never prints secret values.

### F8 · Monitoring and alerting

Why: Operators need live state and early warning rather than after-the-fact logs.

Reach: `https://grafana.petclinic.example.com` → dashboard "Pet Clinic Overview"

- [ ] ISC-43: kube-prometheus-stack is configured with pinned charts and ServiceMonitors for the application, PostgreSQL, and backup freshness.
- [ ] ISC-44: A provisioned Grafana dashboard covers application, JVM, pod, database, storage, certificate, and backup health.
- [ ] ISC-45: Alert rules cover application/database unavailability, crash loops, node failure, PVC pressure, certificate expiry, and stale backup.
- [ ] ISC-46: Anti: Grafana, Prometheus, and Alertmanager are not exposed without authentication and ingress access restrictions.

### F9 · Backup, restore, and recovery

Why: The platform is trustworthy only when both the backup and recovery procedure are proven.

- [ ] ISC-47: The backup CronJob produces a non-empty PostgreSQL custom dump, encrypts it with restic, applies retention, and publishes freshness.
- [ ] ISC-48: A restore-validation Job performs an actual logical restore into disposable PostgreSQL and verifies PetClinic tables.
- [ ] ISC-49: Runbooks cover pod, web-node, database-node, full-environment, credential, and rollback recovery with measured RPO/RTO.
- [ ] ISC-50: Recovery material includes Sealed Secrets keys, restic passwords, cluster tokens, state access, and immutable image identities; off-site copying is documented as a prerequisite or exception.

### F10 · Local proof and documentation

Why: The operator can verify the architecture before spending infrastructure time and hand a reviewer a complete evidence pack.

Reach: `http://localhost:8080` → PetClinic home page after `bash scripts/local-up.sh`

- [ ] ISC-51: A k3d development configuration and local up/ready/down scripts exist.
- [ ] ISC-52: A full local harness pass deploys the cluster, serves PetClinic, captures evidence, and tears down only what it launched.
- [ ] ISC-53: Five version-controlled SVG drawings cover application components, CI/CD, Proxmox infrastructure, Kubernetes architecture, and the two-VPS buildup map.
- [ ] ISC-54: README, architecture, environments, deployment, testing, security, monitoring, backup/restore, DR, rollback, and traceability documents exist.
- [ ] ISC-55: Compose and Caddy are documented only as historical or local tooling, never as an active workload deployment path.
- [ ] ISC-56: The static repository validator passes across structure, secrets, Kubernetes, Terraform, and CI checks.

### F11 · Live acceptance

Why: The code scaffold is not the same result as the operating platform, so live outcomes remain explicit.

- [ ] ISC-57: Each environment has three k3s nodes Ready under its own API endpoint.
- [ ] ISC-58: Development serves PetClinic over trusted HTTPS and its workloads become Ready from the immutable image.
- [ ] ISC-59: Production serves PetClinic over trusted HTTPS after a recorded protected approval of the tested commit.
- [ ] ISC-60: Live Prometheus targets are healthy and Grafana displays application and PostgreSQL data.
- [ ] ISC-61: A live backup exists in restic and a full restore drill produces a readable PetClinic database.
- [ ] ISC-62: Application rollback to a prior immutable image is exercised and recorded with measured recovery time.

### F12 · Two-VPS showcase and evidence

Why: The principal's approved showcase adds one Ubuntu VPS and makes the evidence pack a first-class deliverable, not an afterthought.

- [x] ISC-63: An Ubuntu controller role installs pinned Terraform, kubectl, Helm, Kustomize, Kubeseal, Ansible, Docker, and GitLab Runner automation.
- [x] ISC-64: A Proxmox preparation role verifies virtualization, creates the three pools and least-privilege Terraform identity, and builds the cloud-init template.
- [x] ISC-65: A WireGuard playbook creates a site-to-site private path between the controller and Proxmox without exposing private services on the public internet.
- [x] ISC-66: An HAProxy edge forwards HTTP by hostname and HTTPS by SNI to the correct web VM without terminating Kubernetes TLS.
- [x] ISC-67: Backup jobs copy encrypted restic snapshots to an off-site rest-server on the Ubuntu VPS with separate credentials.
- [x] ISC-68: Redacted evidence capture and an exact screenshot register cover each live demonstration checkpoint.
- [x] ISC-69: CI jobs are routed to `infra` and `docker` runners, and bootstrap stages precede deployment.
- [x] ISC-70: k3s runs Cilium as its CNI and NetworkPolicy engine with flannel and the embedded kube-router policy controller disabled, so newly created backup pods are admitted by policy.

## Test Strategy

| isc | type | check | threshold | tool | anchors_to |
|-----|------|-------|-----------|------|------------|
| ISC-1 | bash | Kubernetes is the only active workload deployment | exit 0 | `bash scripts/check-isc.sh ISC-1` | literal |
| ISC-2 | bash | Terraform declares the seven-VM topology | exactly 7 | `bash scripts/check-isc.sh ISC-2` | literal |
| ISC-3 | bash | No plaintext credentials are tracked | 0 findings | `bash scripts/check-isc.sh ISC-3` | derived: secret-isolation |
| ISC-4 | bash | Workload roles do not install Docker | 0 matches | `bash scripts/check-isc.sh ISC-4` | derived: single-runtime |
| ISC-5 | bash | Pinned application source and revision are present | commit matches | `bash scripts/check-isc.sh ISC-5` | literal |
| ISC-6 | bash | Upstream Maven unit tests pass | exit 0 | `bash scripts/check-isc.sh ISC-6` | literal |
| ISC-7 | bash | PostgreSQL integration coverage is configured | exit 0 | `bash scripts/check-isc.sh ISC-7` | derived: tested-database |
| ISC-8 | bash | Health and Prometheus endpoints are configured | all keys present | `bash scripts/check-isc.sh ISC-8` | literal |
| ISC-9 | bash | Runtime database settings come from environment | all keys present | `bash scripts/check-isc.sh ISC-9` | derived: secret-isolation |
| ISC-10 | bash | Docker build copies local source and downloads none | 0 remote archive matches | `bash scripts/check-isc.sh ISC-10` | literal |
| ISC-11 | bash | Application runtime security contract is present | exit 0 | `bash scripts/check-isc.sh ISC-11` | derived: runtime-hardening |
| ISC-12 | bash | Backup image contains required tools | all tools present | `bash scripts/check-isc.sh ISC-12` | literal |
| ISC-13 | bash | Images build and pass the vulnerability gate | exit 0 | `bash scripts/check-isc.sh ISC-13` | literal |
| ISC-14 | bash | No mutable image is deployed | 0 mutable tags | `bash scripts/check-isc.sh ISC-14` | derived: immutable-delivery |
| ISC-15 | bash | Core application resources exist | all resources present | `bash scripts/check-isc.sh ISC-15` | literal |
| ISC-16 | bash | PostgreSQL StatefulSet, PVC, and ClusterIP exist | all resources present | `bash scripts/check-isc.sh ISC-16` | literal |
| ISC-17 | bash | Pod security and probe controls exist | exit 0 | `bash scripts/check-isc.sh ISC-17` | derived: runtime-hardening |
| ISC-18 | bash | ServiceAccount token and RBAC are restricted | 0 wildcard matches | `bash scripts/check-isc.sh ISC-18` | derived: least-privilege |
| ISC-19 | bash | NetworkPolicies restrict required flows | policies present | `bash scripts/check-isc.sh ISC-19` | derived: network-isolation |
| ISC-20 | bash | Ingress uses host ports and TLS | exit 0 | `bash scripts/check-isc.sh ISC-20` | derived: private-platform |
| ISC-21 | bash | SealedSecret workflow and templates exist | all files present | `bash scripts/check-isc.sh ISC-21` | derived: secret-isolation |
| ISC-22 | bash | Backup and exporter resources exist | all resources present | `bash scripts/check-isc.sh ISC-22` | literal |
| ISC-23 | bash | Data and monitoring services are not host-exposed | 0 forbidden services | `bash scripts/check-isc.sh ISC-23` | derived: network-isolation |
| ISC-24 | bash | Overlays set environment-specific values | required patches present | `bash scripts/check-isc.sh ISC-24` | literal |
| ISC-25 | bash | Both Kustomize overlays render | exit 0 | `bash scripts/check-isc.sh ISC-25` | literal |
| ISC-26 | bash | Rendered manifests pass schema and lint checks | exit 0 | `bash scripts/check-isc.sh ISC-26` | derived: manifest-validity |
| ISC-27 | bash | Bootstrap certificates and secret procedure exist | all files present | `bash scripts/check-isc.sh ISC-27` | literal |

| ISC-28 | bash | Terraform module and three environment roots exist | all roots present | `bash scripts/check-isc.sh ISC-28` | literal |
| ISC-29 | bash | Environment roots define web, database, and backup | 3 VMs per root | `bash scripts/check-isc.sh ISC-29` | literal |
| ISC-30 | bash | Terraform format and validation pass | exit 0 | `bash scripts/check-isc.sh ISC-30` | literal |
| ISC-31 | bash | Remote backend is configured without credentials | exit 0 | `bash scripts/check-isc.sh ISC-31` | derived: reproducible-infrastructure |
| ISC-32 | bash | Terraform outputs provide inventory and addresses | all outputs present | `bash scripts/check-isc.sh ISC-32` | literal |
| ISC-33 | bash | All required Ansible roles exist | all roles present | `bash scripts/check-isc.sh ISC-33` | literal |
| ISC-34 | bash | Active site play uses k3s roles and no Compose workload | exit 0 | `bash scripts/check-isc.sh ISC-34` | derived: single-runtime |
| ISC-35 | bash | Firewall exposes only approved ports | 0 forbidden rules | `bash scripts/check-isc.sh ISC-35` | derived: private-platform |
| ISC-36 | bash | Ansible syntax and lint pass | exit 0 | `bash scripts/check-isc.sh ISC-36` | literal |
| ISC-37 | bash | k3s and ingress use approved exposure model | exit 0 | `bash scripts/check-isc.sh ISC-37` | derived: private-platform |
| ISC-38 | bash | Pipeline defines all required stages | all stages present | `bash scripts/check-isc.sh ISC-38` | literal |
| ISC-39 | bash | Branch and approval deployment rules are correct | exit 0 | `bash scripts/check-isc.sh ISC-39` | derived: controlled-delivery |
| ISC-40 | bash | Deploy uses immutable image, saved plan, and verification | exit 0 | `bash scripts/check-isc.sh ISC-40` | literal |
| ISC-41 | bash | All required security scans exist | exit 0 | `bash scripts/check-isc.sh ISC-41` | derived: devsecops |
| ISC-42 | bash | SSH verification is managed and secrets stay hidden | exit 0 | `bash scripts/check-isc.sh ISC-42` | derived: secure-delivery |
| ISC-43 | bash | Monitoring chart and ServiceMonitors are configured | exit 0 | `bash scripts/check-isc.sh ISC-43` | literal |
| ISC-44 | bash | Grafana dashboard covers required health areas | all panels present | `bash scripts/check-isc.sh ISC-44` | derived: observability |
| ISC-45 | bash | Alert rules cover required failure classes | all alerts present | `bash scripts/check-isc.sh ISC-45` | derived: observability |
| ISC-46 | bash | Monitoring is authenticated and access restricted | exit 0 | `bash scripts/check-isc.sh ISC-46` | derived: network-isolation |
| ISC-47 | bash | Backup CronJob has dump, retention, encryption, freshness | exit 0 | `bash scripts/check-isc.sh ISC-47` | literal |
| ISC-48 | bash | Restore Job performs a logical restore check | exit 0 | `bash scripts/check-isc.sh ISC-48` | literal |
| ISC-49 | bash | Recovery runbooks cover required scenarios | all sections present | `bash scripts/check-isc.sh ISC-49` | derived: recoverability |
| ISC-50 | bash | Recovery material and off-site exception are documented | all items present | `bash scripts/check-isc.sh ISC-50` | derived: recoverability |
| ISC-51 | bash | k3d config and local scripts exist | all files present | `bash scripts/check-isc.sh ISC-51` | literal |
| ISC-52 | bash | Local harness completes and preserves evidence | exit 0 | `bash scripts/check-isc.sh ISC-52` | derived: local-proof |
| ISC-53 | bash | Five architecture SVGs exist and are non-empty | exactly 5 | `bash scripts/check-isc.sh ISC-53` | literal |
| ISC-54 | bash | Required documentation set exists | all files present | `bash scripts/check-isc.sh ISC-54` | literal |
| ISC-55 | bash | Compose and Caddy are historical only | 0 active deployment matches | `bash scripts/check-isc.sh ISC-55` | derived: single-runtime |
| ISC-56 | bash | Static repository validator passes | exit 0 | `bash scripts/check-isc.sh ISC-56` | literal |
| ISC-57 | manual | Both live clusters report three Ready nodes | 6 nodes Ready | operator run of `kubectl get nodes` against dev and prod | derived: live-acceptance |
| ISC-58 | manual | Development serves trusted HTTPS and Ready workloads | HTTP 200 trusted TLS | live `curl --fail` and rollout inspection | derived: live-acceptance |
| ISC-59 | manual | Production serves approved immutable image over HTTPS | approval ID and HTTP 200 | GitLab approval record and live verification | derived: controlled-delivery |
| ISC-60 | manual | Live Prometheus targets and Grafana panels show data | 0 unhealthy targets | Prometheus targets page and Grafana dashboard | derived: observability |
| ISC-61 | manual | Live restic snapshot restores to readable PetClinic database | restore drill succeeds | restic and PostgreSQL restore transcript | derived: recoverability |
| ISC-62 | manual | Rollback to prior image succeeds with recorded timing | rollback complete | kubectl rollout history/undo and application smoke test | derived: recoverability |
| ISC-63 | bash | Ubuntu controller role and playbook install pinned automation tools | exit 0 | `bash scripts/check-isc.sh ISC-63` | derived: reproducible-controller |
| ISC-64 | bash | Proxmox role verifies KVM, creates pools, and defines template 9000 | exit 0 | `bash scripts/check-isc.sh ISC-64` | derived: reproducible-infrastructure |
| ISC-65 | bash | WireGuard keys and isolated peer routing are automated | exit 0 | `bash scripts/check-isc.sh ISC-65` | derived: private-platform |
| ISC-66 | bash | Edge host routing preserves TLS and separates environments | exit 0 | `bash scripts/check-isc.sh ISC-66` | derived: private-platform |
| ISC-67 | bash | Backup copies to a separate encrypted off-site repository | exit 0 | `bash scripts/check-isc.sh ISC-67` | derived: recoverability |
| ISC-68 | bash | Evidence capture and screenshot register exist | exit 0 | `bash scripts/check-isc.sh ISC-68` | derived: evidence |
| ISC-69 | bash | CI runner routing and bootstrap stage ordering are explicit | exit 0 | `bash scripts/check-isc.sh ISC-69` | derived: controlled-delivery |
| ISC-70 | bash | Cilium replaces flannel and kube-router for CNI and policy | exit 0 and new backup pod reaches PostgreSQL | `bash scripts/check-isc.sh ISC-70` and `bash scripts/local-up.sh` | derived: network-isolation |

## Harness

```yaml
surface: kubernetes-web
targets:
  local: http://localhost:8080
  dev: https://dev.petclinic.example.com
  prod: https://petclinic.example.com
launch: bash scripts/local-up.sh
ready: bash scripts/local-ready.sh
ready_timeout: 300s
doctor: bash scripts/validate.sh
drive: interceptor
identity: PetClinic demo data; no application login in the baseline
seed: Kubernetes init container runs the pinned PetClinic PostgreSQL initialization
isolation: serial
evidence: ./.harness/evidence
teardown: bash scripts/local-down.sh
```

## Decisions

- 2026-12-02 11:12: The principal approved the seven-VM k3s plan with "yeah good execute this plan". L3 and L2 in the approved plan are ratified; this ISA expands them into verifiable criteria.
- 2026-12-02 11:12: Docker is restricted to image builds, k3d, and VM101. k3s nodes use containerd; no Compose workload role remains active.
- 2026-12-02 11:12: ingress-nginx runs on the web VM with host ports because k3s ServiceLB and Traefik are disabled. This closes the exposure gap in the supplied walkthrough.
- 2026-12-02 11:12: The application image builds from repository-root context so the Dockerfile can copy local `app/` source. Building only `docker/app` cannot work.
- 2026-12-02 11:12: Project PodDisruptionBudget is omitted while all production application replicas sit on one web node; a PDB would block node drain without providing node-level availability.
- 2026-12-02 11:12: Live criteria ISC-57 through ISC-62 cannot close without Proxmox, GitLab, DNS, secrets, and approval inputs. Static repository work proceeds without pretending those outcomes exist.
- 2026-12-02 11:12: Absence review skipped because this Cline session exposes no fresh-context subagent dispatch. A self-review is recorded here as the substitute, with the limitation visible.
- 2026-12-02 11:12: The supplied PDF could not be decoded by available local tools, so the pasted walkthrough and inspected existing scaffold are the requirements source.
- 2026-12-02 11:12: The backup VM protects against a workload-node loss but not Proxmox-host or site loss. Off-site encrypted replication remains an explicit production prerequisite or approved exception.
- 2026-12-06: The principal approved the two-VPS showcase topology. Proxmox hosts all seven VMs; the Ubuntu VPS is the Ansible controller, infrastructure runner, public edge, and encrypted off-site backup target.
- 2026-12-06: VM101 remains the privileged Docker build/test runner. The Ubuntu runner uses the shell executor for infrastructure, deployment, and verification jobs.
- 2026-12-06: Public HTTP/HTTPS terminates at HAProxy on Ubuntu. HTTPS is passed through by SNI so cert-manager and ingress-nginx remain authoritative inside each cluster.
- 2026-12-06: The first environment bootstrap is intentionally explicit. Repeatable delivery is automated after cluster bootstrap, while secret enrollment and production approval remain human gates.
- 2026-12-07: k3s's embedded kube-router policy controller silently stops programming pods created after an initial policy sync in a fresh namespace (upstream k3s issue #15039). This rejected every new backup pod with `ECONNREFUSED` while pre-existing application connections stayed alive. Reproduced under k3s v1.31.5, including after a full controller restart and with namespace-level and pod-level peers. Cilium 1.20.5 replaces flannel and kube-router; kube-proxy remains in place.

## Verification

- 2026-12-06: `bash scripts/validate.sh` — PASS static repository validation.
- 2026-12-06: `bash scripts/check-isc.sh ISC-63` through `ISC-69` — all seven new criteria PASS.
- 2026-12-06: Terraform `fmt -check -recursive` — exit 0; `init -backend=false` and `validate` — exit 0 for ops, dev, and prod.
- 2026-12-06: Docker `python:3.12-slim` validation — Ansible syntax checks PASS; ansible-lint PASS on 51 files; yamllint exit 0 with document-start warnings only.
- 2026-12-06: Fixed pre-existing `cacheable` placement in the k3s server role and invalid HTML marker in `.gitlab-ci.yml`.
- 2026-12-07: Reproduced the backup failure with `pg_dump` from a backup-labelled pod: `Connection refused` from 10.42.2.4 while the existing application connection stayed healthy. Node iptables showed no `KUBE-POD-FW` chain for the new pod, matching k3s issue #15039.
- 2026-12-07: `bash scripts/check-isc.sh ISC-70` — PASS; `bash scripts/validate.sh` — PASS.
- 2026-12-07: Fresh three-node k3d harness with flannel/kube-router disabled and Cilium 1.20.5 — all nodes Ready; Cilium DaemonSet 3/3; application, PostgreSQL, rest-server, and Pushgateway Ready.
- 2026-12-07: `bash scripts/local-up.sh` — PASS end to end. Backup log shows `snapshot 5e5bea9f saved` and `processed 1 files, 14.316 KiB`; restore log shows `restored_owner_count=10` and a clean PostgreSQL shutdown. Evidence: `.harness/evidence/local-pass.txt`, `petclinic-backup-manual.log`, `petclinic-restore-manual.log`.
- 2026-12-07: Fixed two latent local/backup defects found by the gate: rest-server rejected the Apache `$apr1$` entry, and restic had no writable cache or temp directory under the read-only root. htpasswd is now bcrypt and both paths live under `/work`.

## Remaining Work

- [ ] Bootstrap the Ubuntu controller, Proxmox host, WireGuard path, and off-site rest-server with real VPS access and encrypted inventory values.
- [ ] Provision VM101 and the six workload VMs in the approved Proxmox pools after confirming capacity and addresses.
- [ ] Create protected GitLab environments, variables, registry, runner tags, and branch approvals.
- [ ] Seal environment credentials with the actual cluster certificates and escrow both Sealed Secrets private keys.
- [ ] Create DNS records and firewall/NAT rules, then verify cert-manager staging and production issuance.
- [x] Run the full local k3d harness on a host with Docker, k3d, kubectl, Helm, and Trivy installed.
- [ ] Execute live backup, full restore, application rollback, and recovery-time measurements for ISC-57 through ISC-62.
- [ ] Prove the off-site snapshot identity and a restore path before calling Proxmox-host loss recoverable.
- [ ] Capture the 24+ screenshot groups and publish the evidence index after live acceptance.

## Articulation Log

### 2026-12-02 11:12 · restate

The principal was shown L3 and L2 in the approved planning response and replied "yeah good execute this plan". No wording correction was requested. The approved VM topology, Docker boundary, and static-versus-live verification boundary stand.

<!-- APPEND -->
