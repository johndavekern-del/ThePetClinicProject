# Testing

## Test layers

| Layer | Tool | Where |
|---|---|---|
| Application unit tests | Maven Surefire | Local and GitLab |
| PostgreSQL integration | Testcontainers and JUnit | Local and GitLab DinD |
| API/page smoke | Spring Boot random-port tests | Maven verification |
| Static repository contract | `scripts/validate.sh` and `scripts/check-isc.sh` | Local and CI |
| Kubernetes rendering | Kustomize, kubeconform, kube-linter | Local and CI |
| Local end-to-end | k3d, Cilium, plus `scripts/local-up.sh` | Operator workstation |
| Live deployment | Rollout status, node readiness, HTTPS actuator health | GitLab verify jobs |
| Platform automation | Ansible syntax, lint, idempotent site run, controller/Proxmox/WireGuard playbooks | Controller and CI |
| Public edge | HAProxy config check plus HTTPS hostname and SNI routing | Controller and live clients |
| Evidence | Redacted cluster snapshot and checksummed raw logs | Controller |
| Backup | CronJob run, Pushgateway freshness, and matching off-site snapshot | Cluster and Ubuntu |
| Restore | Full `pg_restore` into disposable PostgreSQL | Scheduled Job and manual drill |

## Application tests

```bash
cd app
./mvnw --batch-mode --no-transfer-progress test
./mvnw --batch-mode --no-transfer-progress verify
```

The unit suite is mandatory. PostgreSQL integration tests use `org.testcontainers:testcontainers-postgresql` and the `postgres` Spring profile. They skip only when Docker is unavailable; GitLab runs them with a Docker-in-Docker service.

## Static criteria checks

The ISA table is executable:

```bash
bash scripts/check-isc.sh ISC-1
bash scripts/check-isc.sh ISC-56
```

Rows ISC-57 through ISC-62 are manual live checks and fail honestly until their operator evidence exists. They must not be marked complete from static files.

## Kubernetes validation

```bash
kubectl kustomize k8s/overlays/dev > /tmp/dev.yaml
kubectl kustomize k8s/overlays/prod > /tmp/prod.yaml
kubeconform -strict -summary /tmp/dev.yaml
kubeconform -strict -summary /tmp/prod.yaml
kube-linter lint k8s/base
```

## Local harness

```bash
bash scripts/local-up.sh
bash scripts/local-ready.sh
```

Success means the local image is deployed on a three-node k3d cluster with Cilium, application and database rollouts are complete, `/actuator/health` returns `UP`, the PetClinic home page renders, and a fresh backup plus full restore Job completes. Evidence remains in `.harness/evidence/`.

## Platform and live evidence

Validate the platform playbooks without touching a live system:

```bash
bash scripts/validate.sh
bash scripts/check-isc.sh ISC-63
bash scripts/check-isc.sh ISC-69
bash scripts/check-isc.sh ISC-70
```

After a live cluster exists, collect redacted operational evidence:

```bash
KUBECONFIG=/secure/dev-kubeconfig \
  bash scripts/capture-evidence.sh dev https://dev.example.com/actuator/health
```

A live pass requires all captured commands to exit successfully. The exact screenshot frames and timing are in [the two-VPS showcase plan](two-vps-showcase-plan.md).

```bash
bash scripts/local-down.sh
```

## Pipeline gates

A failed unit test, integration test, schema check, HIGH/CRITICAL image finding, dependency CVSS of 7 or above, leaked secret, or unhealthy rollout blocks delivery. Production does not deploy unless the commit is on protected `main` and an approver starts the manual protected job.
