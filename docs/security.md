# Security

## Implemented controls

| Control | Implementation | Evidence |
|---|---|---|
| Image vulnerability scanning | Trivy fails on unreviewed HIGH/CRITICAL findings | `security:image` artifacts |
| Configuration scanning | Trivy scans Docker and Kubernetes files | `security:config` output |
| Dependency scanning | OWASP Dependency-Check fails at CVSS 7 | `security:dependencies` report |
| Secret scanning | Gitleaks scans commits and merge requests | `validate:secrets` |
| Dockerfile lint | hadolint fails on error-level findings | `validate:dockerfile` |
| Kubernetes validation | kubeconform and kube-linter | `validate:kubernetes` |
| Secret management | Protected GitLab variables and Sealed Secrets | `k8s/bootstrap/` and sealed overlays |
| HTTPS | ingress-nginx and cert-manager | Live TLS certificate and verify job |
| RBAC | Non-token-mounting ServiceAccount with get-one-ConfigMap Role | `k8s/base/app-rbac.yml` |
| Runtime hardening | Non-root UID, seccomp, read-only root, dropped capabilities, resource limits | Deployment/StatefulSet manifests |
| Network segmentation | Cilium enforces default-deny NetworkPolicies and explicit flows | `k8s/base/network-policies.yml`, `k8s/cilium/values.yml` |
| Host firewall | UFW permits SSH, API, kubelet, Cilium VXLAN and health probes, and web ports only | Common Ansible role |
| SSH host verification | Managed known-first-use with `StrictHostKeyChecking=accept-new` and persistent known hosts | Ansible inventory and CI |

## Identity and access

- Proxmox API access is restricted to the Terraform token and administrator network.
- SSH is key-only, root login disabled, and limited to the administrator CIDR.
- Production deployment requires protected branch, protected environment, and manual approval.
- VM101's Docker runner carries build credentials transiently and no application data.
- The Ubuntu `infra` runner reaches Proxmox and clusters only through WireGuard.
- Public HTTP/HTTPS terminates at HAProxy on Ubuntu; unknown hosts and TLS SNI values are rejected.
- Grafana is authenticated with a Sealed Secret and restricted by ingress CIDR annotation.
- Prometheus and Alertmanager have no public ingress or host port.
- The off-site rest-server binds only to the Ubuntu WireGuard address and authenticates with a separate htpasswd.

## Image policy

- Application and backup images are tagged with the commit SHA.
- Kubernetes manifests never deploy `latest`.
- Images run as non-root.
- The application image uses a read-only root filesystem with only `/tmp` writable.
- Capabilities are dropped and privilege escalation is disabled.

## Secret policy

No plaintext credential belongs in Git. The sealing script creates each Secret in a temporary directory with mode 0700, seals it against the target cluster's public certificate, and deletes the temporary plaintext on exit.

The off-site restic repository uses an htpasswd line stored only in the encrypted Ansible inventory and a repository encryption password separate from the primary repository. The backup Job writes the destination password to a mode-0600 temporary file inside an emptyDir and removes it before completion.

SealedSecrets are cluster-specific. Back up each controller private key and store it outside GitLab. Without that key, committed SealedSecrets cannot be recovered.

## Known gaps

- Single control-plane and ingress node limit availability.
- The off-site copy reduces data-loss risk but does not provide Proxmox high availability.
- The Ubuntu controller and edge are single points of failure for remote automation and public ingress.
- The local k3d root credentials are ephemeral and exist only for local proof.
- No external identity provider is integrated for Grafana; the local administrator account is the baseline.
- Live security claims require pipeline and cluster evidence and remain open in `ISA.md`.
