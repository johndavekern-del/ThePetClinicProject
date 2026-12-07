# Environments

## Isolation model

Development and production share code and manifest structure, never state or credentials. Each environment has its own VLAN, Terraform state, k3s API, kubeconfig, Sealed Secrets controller key, registry pull secret, database password, restic repository credentials, DNS records, and GitLab environment.

The Ubuntu VPS is outside both workload clusters. It holds the `infra` runner, Terraform/Ansible tooling, HAProxy routing, WireGuard hub, and off-site restic service. VM101 holds the privileged Docker runner. Neither is an application workload node.

| Control | Development | Production |
|---|---|---|
| Branch | `dev` | `main` with protected approval |
| VLAN | 20 | 30 |
| Subnet example | `10.20.10.0/24` | `10.30.10.0/24` |
| Terraform state | `pet-clinic-dev` | `pet-clinic-prod` |
| GitLab environment | `development/petclinic` | `production/petclinic` |
| App replicas | 1 | 2 |
| Database PVC | 10 GiB | 30 GiB |
| Backup PVC | 20 GiB | 50 GiB |
| App requests | 250m / 512Mi | 500m / 768Mi |
| TLS issuer | Let's Encrypt production | Let's Encrypt production |
| App hostname | `dev.petclinic.example.com` | `petclinic.example.com` |
| Grafana hostname | `grafana.dev.petclinic.example.com` | `grafana.petclinic.example.com` |

## VM allocation

| Host | Role | Address |
|---|---|---|
| Ubuntu VPS | Controller, `infra` runner, edge, WireGuard hub, off-site restic | Public IP + `10.77.0.1/32` |
| Proxmox VPS | Hypervisor and private-network gateway | Public IP + `10.77.0.2/32` |

| VMID | Name | Address | vCPU | RAM | Disk |
|---:|---|---|---:|---:|---:|
| 101 | `ops-petclinic-runner` | `10.10.0.10` | 2 | 4 GiB | 80 GiB |
| 201 | `dev-petclinic-web` | `10.20.10.11` | 2 | 4 GiB | 40 GiB |
| 202 | `dev-petclinic-database` | `10.20.10.12` | 2 | 4 GiB | 40 GiB |
| 203 | `dev-petclinic-backup` | `10.20.10.13` | 1 | 2 GiB | 50 GiB |
| 301 | `prod-petclinic-web` | `10.30.10.11` | 4 | 8 GiB | 60 GiB |
| 302 | `prod-petclinic-database` | `10.30.10.12` | 4 | 8 GiB | 80 GiB |
| 303 | `prod-petclinic-backup` | `10.30.10.13` | 2 | 4 GiB | 100 GiB |

These are planning defaults. Verify free Proxmox capacity and non-overlapping addresses before applying.

## Network ports

| Port | Source | Destination | Purpose |
|---|---|---|---|
| 22/tcp | Admin CIDR | All VMs | SSH and Ansible |
| 51820/udp | Proxmox public IP | Ubuntu WireGuard | Encrypted site-to-site transport |
| 8006/tcp | WireGuard and admin CIDR | Proxmox | API and console |
| 8000/tcp | Private VLANs over WireGuard | Ubuntu off-site rest-server | Encrypted backup copy |
| 6443/tcp | Admin CIDR and agents | Web VM | Kubernetes API |
| 10250/tcp | Cluster nodes | Cluster nodes | Kubelet |
| 8472/udp | Cluster nodes | Cluster nodes | Cilium VXLAN |
| 4240/tcp | Cluster nodes | Cluster nodes | Cilium health probes |
| ICMP | Cluster nodes | Cluster nodes | Cilium health checks |
| 80/443/tcp | Approved clients | Web VM | HTTPS ingress |

PostgreSQL, rest-server, Prometheus, Grafana, and Alertmanager expose no host ports. Services are ClusterIP or reachable through ingress with authentication.

## Required environment variables

Terraform variables are supplied through `TFVARS_OPS_FILE`, `TFVARS_DEV_FILE`, and `TFVARS_PROD_FILE`. The Proxmox token is a separate protected `TF_VAR_proxmox_api_token`. Runtime credentials are protected, masked, and environment-scoped in GitLab. See `README.md` for the complete list.

Both GitLab runner authentication tokens and the off-site rest-server htpasswd belong in the encrypted Ansible bootstrap inventory, not in GitLab variables. The Kubernetes off-site repository URL and repository encryption password are environment-scoped CI variables consumed by the sealing script.
