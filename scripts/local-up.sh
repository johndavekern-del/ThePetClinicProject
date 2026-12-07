#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${repo_root}"
mkdir -p .harness/evidence

for command in docker k3d kubectl openssl helm; do
  command -v "${command}" >/dev/null || { echo "Missing ${command}" >&2; exit 2; }
done

created_cluster=false
if k3d cluster list --no-headers 2>/dev/null | awk '{print $1}' | grep -qx petclinic-dev; then
  if ! kubectl -n kube-system get daemonset cilium >/dev/null 2>&1; then
    echo "Existing cluster was built without Cilium; run scripts/local-down.sh first." >&2
    exit 3
  fi
else
  k3d cluster create --config k3d/petclinic-dev.yaml
  created_cluster=true
  touch .harness/launched-cluster
fi

for attempt in $(seq 1 90); do
  node_count="$(kubectl get nodes --no-headers 2>/dev/null | wc -l | tr -d ' ')"
  if [ "${node_count}" -ge 3 ]; then
    break
  fi
  sleep 2
done
node_count="$(kubectl get nodes --no-headers 2>/dev/null | wc -l | tr -d ' ')"
test "${node_count}" -ge 3 || { echo "k3d nodes did not register" >&2; exit 1; }

helm repo add cilium https://helm.cilium.io --force-update
helm repo update cilium
helm upgrade --install cilium cilium/cilium \
  --namespace kube-system \
  --version "${PETCLINIC_CILIUM_CHART_VERSION:-1.20.5}" \
  --values k8s/cilium/values.yml
kubectl -n kube-system rollout status daemonset/cilium --timeout=600s
kubectl -n kube-system rollout status deployment/cilium-operator --timeout=600s
kubectl wait --for=condition=Ready nodes --all --timeout=300s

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
kubectl apply -f k8s/monitoring/pushgateway.yml

secret_value() {
  kubectl -n petclinic get secret "$1" -o "jsonpath={.data.$2}" 2>/dev/null |
    base64 -d 2>/dev/null || true
}

db_password="${PETCLINIC_DB_PASSWORD:-$(secret_value petclinic-db password)}"
if [ -z "${db_password}" ]; then
  db_password="$(openssl rand -hex 16)"
fi

restic_password="${PETCLINIC_RESTIC_PASSWORD:-$(secret_value petclinic-restic password)}"
if [ -z "${restic_password}" ]; then
  restic_password="$(openssl rand -hex 16)"
fi

existing_restic_repository="$(secret_value petclinic-restic repository)"
restic_http_password="${PETCLINIC_RESTIC_HTTP_PASSWORD:-}"
if [ -z "${restic_http_password}" ] && [ -n "${existing_restic_repository}" ]; then
  restic_http_password="$(printf '%s' "${existing_restic_repository}" |
    sed -nE 's#^rest:http://[^:]+:([^@]+)@.*#\1#p')"
fi
if [ -z "${restic_http_password}" ]; then
  restic_http_password="$(openssl rand -hex 16)"
fi

restic_user="petclinic"
dsn="postgresql://petclinic:${db_password}@postgres.petclinic.svc.cluster.local:5432/petclinic?sslmode=disable"
htpasswd_entry="$(bash scripts/htpasswd-bcrypt.sh "${restic_user}" "${restic_http_password}")"

kubectl -n petclinic create secret generic petclinic-db \
  --from-literal=password="${db_password}" \
  --from-literal=dsn="${dsn}" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n petclinic create secret generic petclinic-restic \
  --from-literal="repository=rest:http://${restic_user}:${restic_http_password}@rest-server.petclinic.svc.cluster.local:8000/petclinic/" \
  --from-literal=password="${restic_password}" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n petclinic create secret generic petclinic-restic-http \
  --from-literal="htpasswd=${htpasswd_entry}" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n petclinic create secret docker-registry gitlab-registry \
  --docker-server=registry.local \
  --docker-username=local \
  --docker-password=local \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -k k8s/overlays/local
kubectl -n petclinic rollout restart deployment/rest-server

bash scripts/local-ready.sh
bash scripts/local-verify.sh
{
  echo "cluster_created_this_run=${created_cluster}"
  echo "server_node=${server_node}"
  echo "database_node=${agent_nodes[0]}"
  echo "backup_node=${agent_nodes[1]}"
  date -u +"completed_at=%Y-%m-%dT%H:%M:%SZ"
} >.harness/evidence/local-pass.txt
echo "Local harness passed; evidence is in .harness/evidence/local-pass.txt"
