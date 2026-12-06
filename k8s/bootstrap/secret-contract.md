# Secret contract

No plaintext Secret is committed. The deployment pipeline creates each Secret in a temporary directory, seals it with the target cluster's public certificate, and writes only the SealedSecret document.

| Secret | Namespace | Keys | Consumer |
|---|---|---|---|
| `petclinic-db` | `petclinic` | `password`, `dsn` | Application, PostgreSQL, exporter |
| `petclinic-restic` | `petclinic` | `repository`, `password`, optional `offsite-repository`, `offsite-password` | Backup and restore jobs |
| `petclinic-restic-http` | `petclinic` | `htpasswd` | rest-server |
| `gitlab-registry` | `petclinic` | Docker config JSON | Application and backup image pulls |
| `grafana-admin` | `monitoring` | `admin-user`, `admin-password` | Grafana |

## Generate

```bash
export ENVIRONMENT=dev
export SEALED_SECRETS_CERT=/secure/path/sealed-secrets-dev.pem
export PETCLINIC_DB_PASSWORD='...'
export PETCLINIC_DB_DSN='postgresql://petclinic:...@postgres.petclinic.svc.cluster.local:5432/petclinic?sslmode=disable'
export PETCLINIC_RESTIC_PASSWORD='...'
export PETCLINIC_RESTIC_HTTP_PASSWORD='...'
export PETCLINIC_RESTIC_OFFSITE_REPOSITORY='rest:http://petclinic:...@10.77.0.1:8000/petclinic/'
export PETCLINIC_RESTIC_OFFSITE_PASSWORD='...'
export PETCLINIC_RESTIC_HTTP_USER=petclinic
export GRAFANA_ADMIN_PASSWORD='...'
export GITLAB_REGISTRY_SERVER=registry.example.com
export GITLAB_REGISTRY_USERNAME=...
export GITLAB_REGISTRY_PASSWORD=...
bash scripts/seal-secrets.sh
```

## Apply

The pipeline applies `k8s/overlays/<environment>/sealedsecrets.yaml` before workloads. Reusing a SealedSecret from another cluster fails because its controller key differs.

Export and escrow both controller private keys:

```bash
kubectl -n kube-system get secret \
  -l sealedsecrets.bitnami.com/sealed-secrets-key=active \
  -o yaml > sealed-secrets-key.yaml
```

Encrypt and store that file outside the repository. Losing it makes every committed SealedSecret unrecoverable.
