# Two-VPS automated showcase plan

## Purpose

This is the execution and evidence guide for the approved two-VPS topology. Proxmox hosts all seven VMs. A separate Ubuntu VPS is the automation controller, GitLab infrastructure runner, public HTTP/HTTPS edge, WireGuard hub, and encrypted off-site restic target.

The showcase is complete only when the infrastructure, pipeline, application, monitoring, backup, restore, and rollback claims are supported by raw logs and screenshots tied to a Git commit and pipeline.

![Two-VPS buildup map](diagrams/buildup.svg)

## Delivery boundary

One-time actions remain explicit:

- Install or select the provider's supported Proxmox image.
- Install or select the Ubuntu VPS image.
- Create DNS records and the private GitLab project.
- Create GitLab runner authentication tokens and protected variables.
- Create the least-privilege Proxmox API token after the Proxmox playbook creates its user and role.
- Seal credentials against each cluster certificate.
- Approve production deployment.
- Put real values in the encrypted Ansible variable file.

Everything after those inputs is driven by Ansible, Terraform, GitLab CI, Kustomize, and kubectl.

## Pre-flight gate

| Item | Minimum |
|---|---|
| Proxmox VPS | 20–24 vCPU, 48 GiB RAM, 550–600 GiB storage, `/dev/kvm`, nested virtualisation, provider-supported Proxmox image |
| Ubuntu VPS | 4 vCPU, 8 GiB RAM, 100 GiB OS/build space plus off-site backup capacity, Ubuntu 24.04 LTS |
| Public networking | Static public IPv4 on both VPSs, or an equivalent provider-supported design |
| DNS | Application and Grafana records point to the Ubuntu public address |
| GitLab | Private project, Container Registry, protected branches/environments, approval rule |
| Local access | SSH key, Git, and a way to reach Proxmox management UI through the private path |
| Ports | Public 80/443 on Ubuntu; WireGuard 51820/UDP restricted to the Proxmox address; SSH restricted to the administrator network |

Do not continue if `/dev/kvm` is absent or the provider does not support nested virtualisation.

## Target paths

| Flow | Path |
|---|---|
| Browser → development | DNS → Ubuntu HAProxy :443 → WireGuard → VM201 ingress :443 |
| Browser → production | DNS → Ubuntu HAProxy :443 → WireGuard → VM301 ingress :443 |
| Terraform | Ubuntu → WireGuard → Proxmox API :8006 |
| GitLab build/test | VM101 Docker runner → GitLab registry |
| GitLab infrastructure | Ubuntu shell runner → Terraform, Ansible, kubectl |
| Primary backup | VM203/VM303 → rest-server in the cluster |
| Off-site backup | Backup Job → WireGuard → Ubuntu rest-server :8000 |
| Authentication traffic | cert-manager HTTP-01 through Ubuntu HTTP Host routing to the correct web VM |

HTTPS is not terminated at the Ubuntu edge. HAProxy reads the TLS SNI and passes the encrypted connection to the correct ingress-nginx endpoint.

## Target VMs

| VMID | Name | Purpose |
|---:|---|---|
| 101 | `ops-petclinic-runner` | Docker build/test runner |
| 201–203 | `dev-petclinic-*` | Development k3s web, database, backup |
| 301–303 | `prod-petclinic-*` | Production k3s web, database, backup |

## Phase 1 — Prepare GitLab and secrets

1. Create the private GitLab project and enable Container Registry.
2. Protect `main` and `dev`; require merge requests and passing pipelines.
3. Create `development/petclinic`, `production/petclinic`, and `operations/petclinic`.
4. Require an approval for production.
5. Create an `infra` runner with the `infra` tag. Use the Ubuntu controller for this runner.
6. Create a `docker` runner with the `docker` tag. Use VM101 and allow privileged Docker-in-Docker because the Maven/Testcontainers and image-build jobs require it.
7. Store both runner authentication tokens in the encrypted Ansible variable file.
8. Create protected, masked, environment-scoped variables from `README.md`.
9. Add `PETCLINIC_RESTIC_OFFSITE_REPOSITORY` and `PETCLINIC_RESTIC_OFFSITE_PASSWORD` for each environment.

Create the GitLab tokens and variables before the controller playbook because the controller registers its runner during bootstrap.

## Phase 2 — Fill the platform inventory

Copy `ansible/inventories/example/platform.yml` to a protected location and replace:

- Both public addresses.
- Administrator CIDR.
- Domain names.
- Development and production web private addresses.
- Proxmox bridge, datastore, and template ID.

Put these values in a separate encrypted file passed as the second argument to the bootstrap script:

- `pet_clinic_gitlab_runner_token`
- `pet_clinic_offsite_rest_server_htpasswd`
- Any future host credentials

Generate the htpasswd line without exposing the password in shell history:

```bash
read -r -s -p "Off-site repository password: " OFFSITE_PASSWORD
printf 'petclinic:%s\n' "$(openssl passwd -apr1 "${OFFSITE_PASSWORD}")"
unset OFFSITE_PASSWORD
```

Store the resulting line as `pet_clinic_offsite_rest_server_htpasswd` in the encrypted file.

## Phase 3 — Bootstrap the controller, Proxmox, and private path

Clone the repository on the Ubuntu VPS and run:

```bash
cd /opt/petclinic
sudo bash scripts/bootstrap-platform.sh \
  /secure/platform.yml \
  /secure/platform-secrets.yml
```

Run the bootstrap with root privilege because the controller play applies system packages, Docker, the runner, the firewall, and services locally.

The script executes in this order:

1. `controller.yml`: installs pinned Terraform, kubectl, Helm, Kustomize, Kubeseal, Ansible, Docker, HAProxy, and the `infra` runner.
2. `proxmox.yml`: verifies KVM and VLAN support, creates the three pools, creates the Terraform role and user, optionally prepares private VLAN gateways and NAT, and creates template 9000.
3. `network.yml`: generates WireGuard identities on both hosts and configures the encrypted site-to-site path.
4. `services.yml`: starts the off-site rest-server on the controller WireGuard address.

After the Proxmox playbook prints the token command, create the token and store only its secret in GitLab:

```bash
pveum user token add terraform-prov@pve terraform --privsep 0
```

Verify without exposing private keys:

```bash
wg show
systemctl status petclinic-offsite-rest-server --no-pager
ssh root@10.77.0.2 pvesh get /version
```

Use a Proxmox API endpoint whose TLS certificate matches its hostname. If the provider supplies an untrusted certificate, install its CA on the controller rather than disabling verification.

## Phase 4 — Validate and provision operations first

On the controller:

```bash
cd /opt/petclinic
bash scripts/validate.sh
terraform -chdir=terraform/environments/ops init
terraform -chdir=terraform/environments/ops validate
terraform -chdir=terraform/environments/ops plan -out=tfplan
terraform -chdir=terraform/environments/ops apply tfplan
terraform -chdir=terraform/environments/ops output -raw ansible_inventory \
  >ansible/inventories/generated/ops.yml
ansible-playbook -i ansible/inventories/generated/ops.yml \
  ansible/playbooks/ops-runner.yml \
  -e pet_clinic_gitlab_runner_token="$VM101_RUNNER_TOKEN"
```

Add `--private-key` or use an SSH agent appropriate for the controller. Confirm VM101 is online in Proxmox and both GitLab runners are online before starting the first full pipeline.

## Phase 5 — Provision development through GitLab

Run these manual jobs in order on `dev`:

```text
plan:dev
→ apply:dev
→ bootstrap:dev
```

Seal development credentials against the development cluster certificate:

```bash
export ENVIRONMENT=dev
export SEALED_SECRETS_CERT=/secure/sealed-secrets-dev.pem
# Set the variables from k8s/bootstrap/secret-contract.md.
bash scripts/seal-secrets.sh
git add k8s/overlays/dev/sealedsecrets.yaml
git commit -m "chore: seal development credentials"
git push origin dev
```

The normal `dev` pipeline now builds, scans, deploys, and verifies. `deploy:dev` follows the `bootstrap-dev` stage, so the first deployment cannot race the cluster bootstrap.

## Phase 6 — Prove development

1. Wait for `verify:dev`.
2. Open the development application over HTTPS.
3. Add an owner, pet, and visit using a unique name.
4. Delete the application pod.
5. Wait for its replacement and prove the record survived.
6. Open Grafana and Prometheus.
7. In development only, scale the application to zero, wait for `PetClinicApplicationDown`, restore it, and capture resolution.

Run the evidence collector with the current kubeconfig:

```bash
KUBECONFIG=/secure/dev-kubeconfig \
  bash scripts/capture-evidence.sh dev https://dev.example.com/actuator/health
```

## Phase 7 — Promote production

1. Merge the tested `dev` commit into protected `main`.
2. Run `plan:prod`, review the saved plan, then `apply:prod`.
3. Run `bootstrap:prod`.
4. Seal production credentials with the production cluster certificate.
5. Approve the protected `deploy:prod` job.
6. Let `verify:prod` finish.
7. Record the approval identity and the commit SHA.
8. Capture production evidence with the production kubeconfig.

## Phase 8 — Prove backup, off-site copy, restore, and rollback

```bash
ansible-playbook -i ansible/inventories/generated/inventory.yml \
  ansible/playbooks/backup-now.yml
ansible-playbook -i ansible/inventories/generated/inventory.yml \
  ansible/playbooks/restore-check.yml
```

Record:

- Primary snapshot identity and UTC time.
- Off-site snapshot identity, which must match the primary.
- Restore start and end time.
- Restored owner count.
- Measured RPO/RTO.
- Rollback start and end time and both immutable image identities.

## Screenshot register

Save raw PNG files under `evidence/screenshots/`. Do not annotate the originals.

| ID and filename | Take exactly when | Required evidence in the frame |
|---|---|---|
| `S01-architecture.png` | Before provisioning | Two VPSs, seven VMs, VLANs, WireGuard, edge, pipeline, backup path |
| `S02A-proxmox-capacity.png` | After Proxmox installation | Version, CPU, RAM, storage, `/dev/kvm` confirmation |
| `S02B-proxmox-empty.png` | Before first Terraform apply | No Pet Clinic VMs in the pool list |
| `S03A-local-tests.png` | Before the VPS build | Static validation and test summary |
| `S03B-local-restore.png` | After local recovery drill | Backup completion, restore success, nonzero owner count |
| `S04A-proxmox-network.png` | After `proxmox.yml` | Pools, VLAN bridge, private gateways/NAT state |
| `S04B-cloud-template.png` | After template creation | VM9000, cloud-init, guest agent, template state |
| `S05-controller-ready.png` | After `controller.yml` and `network.yml` | Hostname, tool versions, `wg show`, HAProxy config test |
| `S06A-runners-online.png` | After VM101 bootstrap | Both runners online and tagged `infra`/`docker` |
| `S06B-protected-environments.png` | Before first deployment | Protected environments and approvals; secret values hidden |
| `S07A-plan-ops.png` | Before `apply:ops` | Plan creates exactly VM101 |
| `S07B-plan-dev.png` | Before `apply:dev` | Plan creates exactly VM201–203 |
| `S07C-plan-prod.png` | Before `apply:prod` | Plan creates exactly VM301–303 |
| `S08A-terraform-apply.png` | Immediately after apply | Successful Terraform apply |
| `S08B-four-vms.png` | After development apply | VM101 and VM201–203 visible in Proxmox |
| `S09-ansible-first-run.png` | After first development bootstrap | Full command and `PLAY RECAP` with `failed=0` |
| `S10-ansible-idempotent.png` | Immediately after a second run | No unexpected changes and `failed=0` |
| `S11-dev-cluster-ready.png` | Before development deploy | Three Ready nodes and healthy system pods |
| `S12-sealed-secret.png` | Before committing secrets | Encrypted SealedSecret and Secret existence; no secret values |
| `S13-dev-pipeline-green.png` | After `verify:dev` | Green pipeline, branch, commit SHA, pipeline ID |
| `S14A-test-scan-evidence.png` | After pipeline completion | Test totals and passing security gates |
| `S14B-immutable-image.png` | After deployment | Registry/deployed image matches commit SHA |
| `S15A-dev-https.png` | On working development site | PetClinic page and complete HTTPS URL |
| `S15B-dev-certificate.png` | Immediately afterward | Trusted certificate, hostname, issuer, validity |
| `S16A-owner-created.png` | After creating demo data | Unique owner, pet, and visit |
| `S16B-owner-after-pod-replacement.png` | After pod deletion | Replacement pod identity and same record |
| `S17-grafana-live.png` | After generating traffic | Pet Clinic Overview with live values |
| `S18A-prometheus-targets.png` | During normal operation | Application, PostgreSQL, node, and backup targets UP |
| `S18B-alert-firing.png` | During development outage drill | `PetClinicApplicationDown` firing |
| `S18C-alert-resolved.png` | After service restoration | Resolved alert and healthy application |
| `S19A-production-approval.png` | Before production deployment | Protected manual job and approver |
| `S19B-production-pipeline.png` | After `verify:prod` | Green production pipeline and tested commit SHA |
| `S20A-seven-vms.png` | After production bootstrap | All seven VMs, IDs, pools, running state |
| `S20B-production-https.png` | On production application | Working app, complete URL, trusted certificate |
| `S21A-primary-backup.png` | After manual backup | Completed Job, snapshot ID, UTC timestamp |
| `S21B-offsite-backup.png` | After replication | Same snapshot visible from Ubuntu off-site repository |
| `S22-restore-proof.png` | After restore playbook | Restore output, owner count, measured duration |
| `S23A-rollback-command.png` | Before rollback | Rollout history and selected prior revision |
| `S23B-rollback-health.png` | After rollback | Prior image identity, Ready rollout, healthy app |
| `S24-evidence-index.png` | At final acceptance | Evidence index mapped to commits and pipeline IDs |

## Capture rules

- Use 1920×1080 where possible and keep browser zoom at 100%.
- Include the full URL in browser captures.
- In terminal captures, show UTC time, host, command, and result together.
- Redact before capture: tokens, passwords, private keys, kubeconfigs, registration secrets, and real Terraform variable files.
- Keep raw screenshots untouched; annotate copies separately.
- Pair each screenshot with its raw log from `evidence/runs/`.
- Never use a screenshot to claim a live result that its command output does not prove.

## Evidence command

```bash
KUBECONFIG=/secure/<environment>-kubeconfig \
  bash scripts/capture-evidence.sh <environment> https://<domain>/actuator/health
```

The collector writes only non-secret operational state: nodes, pods, workload images, services, ingresses, certificates, Helm releases, PVCs, events, application health, optional restic snapshots, commit identity, and CI metadata. It also produces `SUMMARY.md` and checksums.

## Ten-minute presentation order

1. Architecture and the two VPS roles.
2. Proxmox before/after and the Terraform plans.
3. Ansible first run and idempotent rerun.
4. Development pipeline and immutable image identity.
5. Working HTTPS application and persistence after pod replacement.
6. Grafana, Prometheus, alert firing, and resolution.
7. Production approval and seven-VM view.
8. Primary and off-site backup, restore proof, and rollback.
9. Final evidence index and known limitations.

## Acceptance statement

The project is complete when a fresh operator can follow this runbook, produce the same seven VMs and two clusters, deliver the application by commit, restore a real database, demonstrate rollback, and defend every live claim with a screenshot plus raw evidence. High availability and full-site resilience are not claimed: each environment has one control-plane/web node, and the primary backup shares the Proxmox failure domain even though the encrypted off-site copy reduces data-loss risk.
