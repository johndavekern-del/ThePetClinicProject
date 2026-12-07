# Deployment Guide

The exact screenshot-led live sequence is in [the two-VPS showcase plan](two-vps-showcase-plan.md). This guide describes the operational contracts.

## 1. Prepare the Ubuntu controller and Proxmox

1. Install Ubuntu 24.04 on the controller VPS with key-only SSH and a static public address.
2. Create the GitLab project, runner tokens, protected environments, variables, and DNS records.
3. Copy `ansible/inventories/example/platform.yml` and an encrypted secrets file to protected paths.
4. Clone this repository to `/opt/petclinic` on the controller and run `sudo bash scripts/bootstrap-platform.sh <platform.yml> <secrets.yml>`.
5. The script installs pinned tools and the `infra` runner, prepares Proxmox, builds template 9000, configures WireGuard, and starts the off-site rest-server.
6. Create the least-privilege Proxmox API token printed by the Proxmox playbook. Do not use a root token for routine operation.
7. Confirm the Proxmox VLAN-aware bridge, private VLAN gateways, NAT rules, pools `petclinic-ops`, `petclinic-dev`, and `petclinic-prod`, and KVM support.
8. Verify free storage for at least 450 GiB and 34 GiB of RAM if all seven VMs start together, plus host overhead.

The platform inventory sets `pet_clinic_pve_manage_private_network: true` in the example. Review the bridge layout before applying it; this writes VLAN gateway interfaces and a narrowly scoped NAT/isolation systemd unit on the Proxmox host.

## 2. Prepare GitLab

1. Create a private project and enable Container Registry.
2. Protect `main` and `dev`; require merge requests and passing pipelines.
3. Create protected environments `development/petclinic` and `production/petclinic`.
4. Require at least one approval for production.
5. Register the `infra` runner on Ubuntu with the `infra` tag and the `docker` runner on VM101 with the `docker` tag. VM101 may use privileged Docker-in-Docker; no application workload runs there.
6. Add protected and masked CI/CD variables from `README.md`, including both off-site restic values.
7. Configure HTTP Terraform state, or copy each `backend.gitlab.hcl.example` to a local ignored file.

## 3. Prepare local inputs

```bash
cp terraform/environments/dev/terraform.tfvars.example terraform/environments/dev/terraform.tfvars
cp terraform/environments/prod/terraform.tfvars.example terraform/environments/prod/terraform.tfvars
cp terraform/environments/ops/terraform.tfvars.example terraform/environments/ops/terraform.tfvars
```

Replace every address, node name, datastore, template ID, and SSH public key. Never commit a `terraform.tfvars` containing real values.

## 4. Validate and plan

```bash
terraform fmt -check -recursive terraform
for env in ops dev prod; do
  terraform -chdir="terraform/environments/${env}" init -backend=false
  terraform -chdir="terraform/environments/${env}" validate
done
bash scripts/validate.sh
```

Run `plan:ops`, `plan:dev`, and `plan:prod` in GitLab. Review the saved plans before approving the matching apply jobs.

## 5. Apply infrastructure

Apply in this order:

1. `apply:ops`
2. `apply:dev`
3. `apply:prod`

Each apply consumes only the saved plan artifact. Never edit Terraform-owned VMs manually after this point.

## 6. Bootstrap nodes

VM101 is bootstrapped once with `ansible/playbooks/ops-runner.yml` and its runner token. After that, the `bootstrap:dev` and `bootstrap:prod` jobs consume generated Ansible inventory and run:

```bash
ansible-playbook -i ansible/inventories/generated/inventory.yml \
  --private-key "$HOME/.ssh/id_ed25519" \
  ansible/playbooks/site.yml
```

The play hardens nodes, configures firewall rules, installs the k3s server and agents with flannel and kube-router disabled, installs pinned Cilium, waits for every node to become Ready, then installs ingress-nginx, cert-manager, Sealed Secrets, kube-prometheus-stack, Pushgateway, ServiceMonitors, and alerts.

## 7. Seal credentials

Fetch the public certificate for the target cluster:

```bash
kubeseal --controller-name sealed-secrets-controller \
  --controller-namespace kube-system \
  --fetch-cert > /secure/path/sealed-secrets-dev.pem
```

Set the variables listed in `k8s/bootstrap/secret-contract.md`, then run:

```bash
ENVIRONMENT=dev SEALED_SECRETS_CERT=/secure/path/sealed-secrets-dev.pem bash scripts/seal-secrets.sh
```

Commit only `k8s/overlays/dev/sealedsecrets.yaml`. Escrow the controller private key outside GitLab.

## 8. Deploy development

The `dev` branch pipeline runs:

1. Terraform and configuration validation on the `docker` runner.
2. Maven unit and PostgreSQL integration tests.
3. Image builds tagged by commit SHA.
4. Trivy, dependency, configuration, and secret scans.
5. `plan:dev`, `apply:dev`, and `bootstrap:dev` as the controlled first-run infrastructure sequence on the `infra` runner.
6. `deploy:dev`, which applies sealed secrets and the dev overlay.
7. `verify:dev`, which checks three Ready nodes, application/database readiness, backup CronJobs, and HTTPS health.

After the first bootstrap, repeatable code delivery uses the same pipeline; infrastructure jobs may be skipped when not needed.

## 9. Promote production

1. Merge `dev` into `main` through a reviewed merge request.
2. Confirm the candidate passed tests and all scans.
3. Review a fresh `plan:prod`; apply it only when infrastructure changes exist.
4. Run `bootstrap:prod` after production VMs exist.
5. Seal production credentials against the production cluster certificate.
6. Approve the protected manual `deploy:prod` job.
7. `verify:prod` checks the same live contract against production.

## 10. DNS and firewall

Point application and Grafana DNS records at the Ubuntu public address. HAProxy routes HTTP by Host and HTTPS by SNI to the correct web VM. Open only 80/443 and the peer-restricted WireGuard port to the internet. Permit SSH, Kubernetes API, and Proxmox 8006 only through the administration CIDR or WireGuard. Permit 8472 UDP and 10250 TCP between cluster nodes. The Proxmox NAT/isolation unit permits private VLAN internet egress and blocks development-to-production forwarding.

## 11. First backup and restore drill

```bash
ansible-playbook -i ansible/inventories/generated/inventory.yml ansible/playbooks/backup-now.yml
ansible-playbook -i ansible/inventories/generated/inventory.yml ansible/playbooks/restore-check.yml
```

Confirm the same restic snapshot is visible in the off-site repository on Ubuntu before recording the backup as complete. Record timestamps and measured restore duration under `docs/` evidence or the pipeline record. Do not call disaster recovery complete until the live restore succeeds.
