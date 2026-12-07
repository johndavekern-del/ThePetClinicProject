---
title: "Pet Clinic V1"
subtitle: "Step-by-Step Execution Plan"
author: "Pet Clinic Platform Team"
date: "2 December 2026"
lang: en
toc-title: "Contents"
---

# Purpose

> **Live execution update:** the approved Proxmox-plus-Ubuntu topology, bootstrap order, runner routing, off-site backup, and exact screenshot timing are in [the two-VPS showcase plan](two-vps-showcase-plan.md). This document remains the earlier local/first-delivery sequence and its recorded blocker must be re-tested rather than assumed current.

This document is the operational sequence for completing the Pet Clinic V1 platform. It covers the repository that is already built, the remaining local verification, Proxmox provisioning, k3s bootstrap, GitLab delivery, development deployment, production approval, backup, restore, rollback, and final acceptance.

The repository root is:

`c:\Users\johnd\Desktop\PlaningProjects\Pet Clinic V1.2`

# Current State

| Area | Verified state |
|---|---|
| Repository | Implemented |
| Application image | Built successfully; clean HIGH/CRITICAL Trivy scan |
| Backup image | Built successfully; clean HIGH/CRITICAL Trivy scan |
| Terraform | Ops, dev, and prod roots validate |
| Local k3d cluster | Three nodes Ready |
| PetClinic application | Running locally |
| PostgreSQL | Running locally with exporter |
| rest-server | Running locally |
| Backup | Currently failing with PostgreSQL connection refusal |
| Restore | Not yet proven |
| Proxmox infrastructure | Not provisioned |
| GitLab pipeline | Not yet executed |
| Production | Not deployed |

The immediate next task is **Phase 5: resolve the backup failure**. Do not provision production until local backup and restore both pass.

# Execution Flow

```text
Repository
   |
   v
Build and scan images
   |
   v
Validate Terraform and Kubernetes
   |
   v
Fix local backup
   |
   v
Prove local restore
   |
   v
Configure GitLab and Proxmox
   |
   v
Deploy and verify development
   |
   v
Approve and verify production
   |
   v
Run backup, restore, rollback, and recovery drills
```

# Reference Documents

| Document | Location |
|---|---|
| Repository overview | `README.md` |
| Architecture | `docs/architecture.md` |
| Environment matrix | `docs/environments.md` |
| Deployment guide | `docs/deployment-guide.md` |
| Testing | `docs/testing.md` |
| Security | `docs/security.md` |
| Monitoring | `docs/monitoring.md` |
| Backup and restore | `docs/backup-restore.md` |
| Disaster recovery | `docs/disaster-recovery.md` |
| Rollback | `docs/rollback.md` |
| Requirements traceability | `docs/requirements-traceability.md` |
| Ideal-state criteria | `ISA.md` |

# Phase 1 - Start in the Correct Location

Open a fresh VS Code PowerShell terminal so newly installed tools are available on PATH.

```powershell
Set-Location 'c:\Users\johnd\Desktop\PlaningProjects\Pet Clinic V1'
docker version
kubectl version --client
k3d version
helm version
terraform version
```

Read these files before changing anything:

1. `README.md`
2. `docs/architecture.md`
3. `docs/diagrams/infrastructure.svg`

## Checkpoint

Every command runs, Docker Desktop is active, and the runtime boundary is clear: Docker builds images and runs the local k3d nodes, while k3s runs the deployed workloads.

# Phase 2 - Verify the Application Images

Build the application from the repository root:

```powershell
docker build --pull `
  -f docker/app/Dockerfile `
  -t petclinic/app:local `
  .
```

Build the backup image:

```powershell
docker build --pull `
  -f docker/backup-tools/Dockerfile `
  -t petclinic/backup-tools:local `
  docker/backup-tools
```

Run image vulnerability scans:

```powershell
.\tools\trivy.exe image --severity HIGH,CRITICAL --exit-code 1 petclinic/app:local
.\tools\trivy.exe image --severity HIGH,CRITICAL --exit-code 1 petclinic/backup-tools:local
```

Run Maven verification:

```powershell
docker run --rm `
  -v "${PWD}\app:/workspace" `
  -w /workspace `
  maven:3.9.9-eclipse-temurin-17 `
  mvn --batch-mode --no-transfer-progress verify
```

## Checkpoint

Both images build, Maven verification exits `0`, and Trivy reports zero unreviewed HIGH or CRITICAL findings.

# Phase 3 - Validate the Repository

Run the static checks from Git Bash in the project root:

```bash
bash scripts/validate.sh
```

Render every Kubernetes overlay:

```bash
kubectl kustomize k8s/overlays/dev
kubectl kustomize k8s/overlays/prod
kubectl kustomize k8s/overlays/local
```

Validate Terraform:

```powershell
terraform -chdir=terraform/environments/dev validate
terraform -chdir=terraform/environments/prod validate
terraform -chdir=terraform/environments/ops validate
```

Validate rendered Kubernetes resources:

```powershell
kubectl kustomize k8s/overlays/dev | .\.tools\kubeconform.exe -strict -summary
kubectl kustomize k8s/overlays/prod | .\.tools\kubeconform.exe -strict -summary
.\.tools\kube-linter.exe lint k8s/base
```

## Checkpoint

Static validation, Terraform validation, Kustomize rendering, schema validation, and Kubernetes linting all pass.

# Phase 4 - Prove the Local Three-Node Cluster

Recreate the local harness when a clean test is required:

```bash
bash scripts/local-up.sh
bash scripts/local-ready.sh
```

The harness creates the k3d cluster with flannel and kube-router disabled, installs pinned Cilium, and runs the backup plus full restore gate. A pass writes `.harness/evidence/local-pass.txt`.

Inspect the cluster:

```powershell
kubectl get nodes -o wide
kubectl -n petclinic get pods -o wide
```

Open:

- PetClinic: `http://localhost:8080`
- Health: `http://localhost:8080/actuator/health`

Expected health response:

```json
{"status":"UP"}
```

## Checkpoint

Three nodes are Ready, application, PostgreSQL, and rest-server pods are healthy, and PetClinic serves pages and actuator health locally.

# Phase 5 - Resolve the Current Backup Failure

The application works locally, but the scheduled and manual backup Jobs currently report PostgreSQL connection refusal.

Inspect the failing resources:

```powershell
kubectl -n petclinic get jobs,pods
kubectl -n petclinic logs job/petclinic-backup-manual --tail=150
kubectl -n petclinic get cronjob petclinic-backup -o yaml
kubectl -n petclinic describe cronjob petclinic-backup
```

Verify PostgreSQL itself:

```powershell
kubectl -n petclinic exec postgres-0 -c postgres -- `
  pg_isready -U petclinic -d petclinic
```

Compare the generated backup Job with the known-working diagnostic image. Verify:

1. `PGHOST`, `PGPORT`, `PGUSER`, `PGDATABASE`, and `PGPASSWORD`.
2. The Secret referenced by the Job.
3. Pod labels and NetworkPolicy selectors.
4. Image identity.
5. Command and ConfigMap script contents.

After correcting the configuration, rerun the backup:

```powershell
kubectl -n petclinic delete job petclinic-backup-manual --ignore-not-found
kubectl -n petclinic create job petclinic-backup-manual --from=cronjob/petclinic-backup
kubectl -n petclinic wait `
  --for=condition=complete `
  job/petclinic-backup-manual `
  --timeout=600s
kubectl -n petclinic logs job/petclinic-backup-manual
```

## Checkpoint

The manual backup reaches `COMPLETIONS 1/1` and restic lists a valid snapshot. Do not continue until this passes.

# Phase 6 - Prove Restore and Local Recovery

Create the restore Job from the restore CronJob:

```powershell
kubectl -n petclinic create job petclinic-restore-manual `
  --from=cronjob/petclinic-restore-verify

kubectl -n petclinic wait `
  --for=condition=complete `
  job/petclinic-restore-manual `
  --timeout=600s

kubectl -n petclinic logs job/petclinic-restore-manual
```

The restore must:

1. Restore the latest restic snapshot.
2. Start disposable PostgreSQL.
3. Execute `pg_restore`.
4. Query the restored `owners` table.
5. Report a nonzero owner count.
6. Publish restore success to Pushgateway.

## Checkpoint

Backup and restore both complete successfully. Only then is local disaster recovery demonstrated.

# Phase 7 - Prepare Proxmox

Planned allocation:

| VM IDs | Environment | Nodes |
|---|---|---|
| 101 | Operations | Docker and GitLab runner |
| 201-203 | Development | Web, database, backup |
| 301-303 | Production | Web, database, backup |

In Proxmox:

1. Create a Debian 12 or Ubuntu 24.04 cloud-init template with QEMU guest agent.
2. Configure management VLAN 10, development VLAN 20, and production VLAN 30.
3. Create resource pools `petclinic-ops`, `petclinic-dev`, and `petclinic-prod`.
4. Reserve VM IDs 101, 201-203, and 301-303.
5. Create a least-privilege Terraform API token.
6. Confirm at least 17 vCPU, 34 GiB RAM, and 450 GiB available storage.
7. Create the SSH key pair used by cloud-init and Ansible.

Create local Terraform inputs:

```powershell
Copy-Item terraform/environments/ops/terraform.tfvars.example terraform/environments/ops/terraform.tfvars
Copy-Item terraform/environments/dev/terraform.tfvars.example terraform/environments/dev/terraform.tfvars
Copy-Item terraform/environments/prod/terraform.tfvars.example terraform/environments/prod/terraform.tfvars
```

Replace every template ID, node, datastore, IP address, VLAN, DNS setting, and SSH public key with real values.

## Checkpoint

A disposable template clone boots with networking, QEMU guest agent, and SSH access before any Terraform apply.

# Phase 8 - Provision and Bootstrap Development

Initialize and plan:

```powershell
terraform -chdir=terraform/environments/ops init
terraform -chdir=terraform/environments/ops plan

terraform -chdir=terraform/environments/dev init
terraform -chdir=terraform/environments/dev plan
```

After reviewing both plans:

1. Apply the operations root.
2. Apply the development root.
3. Export the generated Ansible inventory.
4. Run the Ansible site playbook:

```bash
ansible-playbook \
  -i ansible/inventories/generated/inventory.yml \
  ansible/playbooks/site.yml
```

The playbook hardens nodes, installs k3s, joins the agents, and installs ingress, cert-manager, Sealed Secrets, monitoring, and backup support.

Verify:

```powershell
kubectl get nodes -o wide
kubectl get pods -A
kubectl get storageclass
```

## Checkpoint

The development cluster has three Ready nodes, a working local-path StorageClass, and no public PostgreSQL or rest-server listeners.

# Phase 9 - Configure GitLab and Secrets

In GitLab:

1. Create a private project and enable Container Registry.
2. Protect `main` and `dev`.
3. Require merge requests and passing pipelines.
4. Create `development/petclinic` and protected `production/petclinic`.
5. Require approval for production.
6. Register the dedicated Docker runner.
7. Add the protected and masked variables listed in `README.md`.

Generate development secrets:

1. Fetch the development Sealed Secrets public certificate.
2. Set the required secret environment variables.
3. Run:

```bash
ENVIRONMENT=dev \
SEALED_SECRETS_CERT=/secure/path/sealed-secrets-dev.pem \
bash scripts/seal-secrets.sh
```

4. Commit only the resulting SealedSecret.
5. Escrow the Sealed Secrets private key outside the repository.

## Checkpoint

No plaintext secret is committed, development image pulls work, and SealedSecrets decrypt successfully.

# Phase 10 - Deploy Development Through GitLab

Push the repository and allow the `dev` branch pipeline to execute:

```text
validate
  -> test
  -> build commit-SHA images
  -> security scans
  -> deploy:dev
  -> verify:dev
```

After completion:

1. Confirm all pods are Ready.
2. Visit the development application over HTTPS.
3. Check `/actuator/health`.
4. Confirm Grafana requires authentication.
5. Confirm Prometheus has healthy application and PostgreSQL targets.
6. Confirm backup and restore CronJobs exist.
7. Run another manual backup and restore.

## Checkpoint

Development works through the pipeline without manual VM edits, and HTTPS, monitoring, backup, and restore checks pass.

# Phase 11 - Promote Production

1. Merge `dev` into `main` through a reviewed merge request.
2. Review the saved `plan:prod`.
3. Apply production infrastructure only after reviewing every VM change.
4. Run `bootstrap:prod`.
5. Generate production SealedSecrets using the production cluster certificate.
6. Approve the protected manual `deploy:prod`.
7. Allow `verify:prod` to complete.
8. Verify production HTTPS, monitoring, and application health.

## Checkpoint

Production runs the exact tested commit-SHA image, with a recorded approval and successful live verification.

# Phase 12 - Final Acceptance

Complete these drills:

- Daily backup creates a valid restic snapshot.
- Full restore produces a readable PetClinic database.
- Application rollback to a prior immutable image succeeds.
- Infrastructure rebuild works from Terraform and Ansible.
- Alerts fire for application, database, node, storage, certificate, and backup conditions.
- Four architecture diagrams match the implementation.
- Live criteria ISC-57 through ISC-62 are checked against actual tool output.
- RPO and RTO are measured and recorded.
- Off-site encrypted backup is configured or an explicit exception is approved.

# Definition of Done

The project is complete only when local, development, production, backup, restore, monitoring, rollback, and documentation checks all pass.

## Current Blocker

Backup Jobs currently fail with PostgreSQL connection refusal. Diagnose and correct that locally before promotion.

# Important Locations

| Artifact | Absolute path |
|---|---|
| Project root | `c:\Users\johnd\Desktop\PlaningProjects\Pet Clinic V1` |
| This plan source | `c:\Users\johnd\Desktop\PlaningProjects\Pet Clinic V1\docs\step-by-step-plan.md` |
| Deployment guide | `c:\Users\johnd\Desktop\PlaningProjects\Pet Clinic V1\docs\deployment-guide.md` |
| Architecture drawings | `c:\Users\johnd\Desktop\PlaningProjects\Pet Clinic V1\docs\diagrams` |
| Verification criteria | `c:\Users\johnd\Desktop\PlaningProjects\Pet Clinic V1\ISA.md` |
| Generated PDF | `c:\Users\johnd\Desktop\PlaningProjects\Pet Clinic V1\dist\Pet-Clinic-Step-by-Step-Plan.pdf` |

