#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${repo_root}"

kubectl -n petclinic rollout status deployment/petclinic --timeout=600s
kubectl -n petclinic rollout status statefulset/postgres --timeout=600s
kubectl -n petclinic rollout status deployment/rest-server --timeout=300s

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
