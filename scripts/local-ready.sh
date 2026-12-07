#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${repo_root}"

kubectl -n petclinic rollout status deployment/petclinic --timeout=600s
kubectl -n petclinic rollout status statefulset/postgres --timeout=600s
kubectl -n petclinic rollout status deployment/rest-server --timeout=300s
kubectl -n monitoring rollout status deployment/pushgateway --timeout=300s

if [ -f .harness/port-forward.pid ]; then
  kill "$(cat .harness/port-forward.pid)" 2>/dev/null || true
  rm -f .harness/port-forward.pid
fi
mkdir -p .harness/evidence
kubectl -n petclinic port-forward service/petclinic 8080:80 >.harness/evidence/port-forward.log 2>&1 &
echo "$!" >.harness/port-forward.pid
sleep 2

for attempt in $(seq 1 60); do
  if curl --fail --silent --show-error "http://localhost:8080/actuator/health" >.harness/evidence/health.json; then
    grep -q '"status":"UP"' .harness/evidence/health.json
    curl --fail --silent --show-error "http://localhost:8080/" >.harness/evidence/home.html
    grep -qi 'PetClinic' .harness/evidence/home.html
    echo "PetClinic is ready at http://localhost:8080"
    exit 0
  fi
  sleep 5
done

echo "PetClinic did not become ready" >&2
exit 1
