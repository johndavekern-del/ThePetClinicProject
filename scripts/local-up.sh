#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${repo_root}"
mkdir -p .harness/evidence

for command in docker k3d kubectl openssl; do
  command -v "${command}" >/dev/null || { echo "Missing ${command}" >&2; exit 2; }
done

created_cluster=false
if ! k3d cluster list --no-headers 2>/dev/null | awk '{print $1}' | grep -qx petclinic-dev; then
  k3d cluster create --config k3d/petclinic-dev.yaml
  created_cluster=true
  touch .harness/launched-cluster
fi

docker build --pull -f docker/app/Dockerfile -t petclinic/app:local .
docker build --pull -f docker/backup-tools/Dockerfile -t petclinic/backup-tools:local docker/backup-tools
k3d image import -c petclinic-dev petclinic/app:local petclinic/backup-tools:local

server_node="$(kubectl get nodes --no-headers | awk '/server/ {print $1; exit}')"
mapfile -t agent_nodes < <(kubectl get nodes --no-headers | awk '/agent/ {print $1}')
test -n "${server_node}" || { echo "No k3d server node found" >&2; exit 1; }
test "${#agent_nodes[@]}" -ge 2 || { echo "Expected two k3d agents" >&2; exit 1; }
kubectl label node "${server_node}" workload=web --overwrite
kubectl label node "${agent_nodes[0]}" workload=database --overwrite
kubectl label node "${agent_nodes[1]}" workload=backup --overwrite

kubectl create namespace petclinic --dry-run=client -o yaml | kubectl apply -f -

db_password="${PETCLINIC_DB_PASSWORD:-$(openssl rand -hex 16)}"
restic_password="${PETCLINIC_RESTIC_PASSWORD:-$(openssl rand -hex 16)}"
restic_http_password="${PETCLINIC_RESTIC_HTTP_PASSWORD:-$(openssl rand -hex 16)}"
restic_user="petclinic"
dsn="postgresql://petclinic:${db_password}@postgres.petclinic.svc.cluster.local:5432/petclinic?sslmode=disable"
htpasswd="$(openssl passwd -apr1 "${restic_http_password}")"

kubectl -n petclinic create secret generic petclinic-db \
  --from-literal=password="${db_password}" \
  --from-literal=dsn="${dsn}" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n petclinic create secret generic petclinic-restic \
  --from-literal="repository=rest:http://${restic_user}:${restic_http_password}@rest-server.petclinic.svc.cluster.local:8000/petclinic/" \
  --from-literal=password="${restic_password}" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n petclinic create secret generic petclinic-restic-http \
  --from-literal="htpasswd=${restic_user}:${htpasswd}" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n petclinic create secret docker-registry gitlab-registry \
  --docker-server=registry.local \
  --docker-username=local \
  --docker-password=local \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -k k8s/overlays/local
if [ -f .harness/port-forward.pid ]; then
  kill "$(cat .harness/port-forward.pid)" 2>/dev/null || true
fi
kubectl -n petclinic port-forward service/petclinic 8080:80 >.harness/evidence/port-forward.log 2>&1 &
echo "$!" >.harness/port-forward.pid

bash scripts/local-ready.sh
{
  echo "cluster_created_this_run=${created_cluster}"
  echo "server_node=${server_node}"
  echo "database_node=${agent_nodes[0]}"
  echo "backup_node=${agent_nodes[1]}"
  date -u +"completed_at=%Y-%m-%dT%H:%M:%SZ"
} >.harness/evidence/local-pass.txt
echo "Local harness passed; evidence is in .harness/evidence/local-pass.txt"
