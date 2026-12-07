# Architecture

## Design intent

Pet Clinic V1 uses Kubernetes as the only workload deployment mechanism. Docker builds and scans images, runs the dedicated GitLab runners, and provides the local k3d cluster. The six workload VMs run k3s with containerd. Cilium supplies pod networking and enforces NetworkPolicies; k3s's flannel and embedded kube-router policy controller are disabled because kube-router does not reliably program pods created after its initial policy sync.

The live showcase separates control from virtualization. An Ubuntu VPS runs Terraform, Ansible, the `infra` GitLab runner, HAProxy, WireGuard, and the encrypted off-site restic service. A separate Proxmox VPS hosts VM101 and the six environment VMs. Proxmox management, PostgreSQL, rest-server, Prometheus, and Alertmanager are reachable only through the private path.

![Two-VPS buildup map](diagrams/buildup.svg)

![Application architecture](diagrams/application.svg)

## Application components

A browser reaches the web VM through the Ubuntu edge on ports 80 and 443. ingress-nginx terminates trusted TLS with certificates issued by cert-manager, then forwards traffic to the `petclinic` ClusterIP Service. The application Deployment connects to the `postgres` headless Service backed by a one-replica PostgreSQL StatefulSet and a local-path PersistentVolumeClaim.

Prometheus scrapes application actuator metrics, PostgreSQL exporter metrics, node metrics, and backup freshness from Pushgateway. Grafana reads Prometheus and is exposed through ingress-nginx with authentication and an administrator-CIDR allowlist. Alertmanager routes alerts to an operator-approved webhook when configured.

The backup CronJob runs `pg_dump`, verifies the dump, uploads it through restic to rest-server, applies retention, and publishes its timestamp. A weekly CronJob restores the latest snapshot into a disposable PostgreSQL instance inside the job and queries the `owners` table.

## Ubuntu automation and public edge

The Ubuntu VPS is a controlled data-plane participant, not a workload host. It terminates no application TLS: HAProxy forwards HTTP by `Host` and HTTPS by TLS SNI to the selected web VM, preserving cert-manager's certificates inside the cluster. WireGuard connects Ubuntu to the Proxmox host, which routes only to the management, development, and production networks. The off-site rest-server listens only on the WireGuard address.

## Proxmox infrastructure

![Proxmox infrastructure](diagrams/infrastructure.svg)

Terraform creates seven VMs on Proxmox:

- VM101 operations runner on VLAN 10.
- VM201-VM203 development web, database, and backup on VLAN 20.
- VM301-VM303 production web, database, and backup on VLAN 30.

The operations VM exists only for the GitLab runner and operational tooling. It is not part of either application cluster.

## Kubernetes placement

![Kubernetes placement](diagrams/kubernetes.svg)

The web node carries the k3s server, ingress-nginx, application pods, Prometheus, Grafana, Alertmanager, and cert-manager. The database node is labelled `workload=database` and carries PostgreSQL and postgres-exporter. The backup node is labelled `workload=backup` and carries rest-server and backup/restore Jobs.

Local-path storage is node-bound. The StatefulSet and rest-server Deployment therefore carry node selectors, and a pod cannot be rescheduled to another node with its local PVC intact.

## Delivery flow

![CI/CD flow](diagrams/pipeline.svg)

Feature branches run validation and tests only. The `dev` branch builds and scans immutable images, deploys development automatically, and verifies the live rollout. The protected `main` branch requires a manual production deployment. Ansible bootstraps hosts, while Kubernetes deployment uses Kustomize and kubectl.

GitLab routes jobs by tag. VM101's Docker runner executes builds, Maven/Testcontainers tests, security scans, and documentation. The Ubuntu shell runner executes Terraform, Ansible bootstrap, deployment, and live verification because it has the private network path and pinned host tools. Bootstrap stages precede deployment stages, so a first deployment cannot race cluster creation.

## Trust boundaries

- Only the Ubuntu edge exposes public 80 and 443.
- HAProxy forwards only known application and Grafana hostnames and rejects unknown HTTP hosts and TLS SNI values.
- PostgreSQL and rest-server remain ClusterIP-only.
- Cilium enforces default-deny NetworkPolicies and admits only the required application, database, backup, and monitoring flows.
- Grafana uses a sealed administrator secret and a CIDR allowlist.
- Proxmox API access and SSH are restricted to the administrator network and WireGuard path.
- Development and production forward traffic are explicitly separated on the Proxmox host.
- Each environment has separate Terraform state, credentials, Sealed Secrets key, cluster, VLAN, and off-site repository path.

## Availability limits

This design offers component separation, not high availability. One Proxmox host, one control-plane, and one web node form single points of failure. Production application replicas improve process resilience but do not survive loss of the web VM or Proxmox host. Three control-plane nodes, multiple hypervisors, and multiple ingress-capable nodes are future work.
