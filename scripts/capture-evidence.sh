#!/usr/bin/env bash
set -uo pipefail

environment="${1:-}"
health_url="${2:-}"
case "${environment}" in
  dev|prod) ;;
  *) printf 'Usage: %s <dev|prod> [https://health-url/actuator/health]\n' "$0" >&2; exit 2 ;;
esac

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
stamp="$(date -u +%Y%m%dT%H%M%SZ)"
out_dir="${repo_root}/evidence/runs/${stamp}-${environment}"
mkdir -p "${out_dir}"
failed=0
checked=0

record() {
  local name="$1"
  shift
  checked=$((checked + 1))
  {
    printf 'timestamp=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf 'environment=%s\n' "${environment}"
    printf 'command=%s\n' "$*"
    printf '%s\n' '--- output ---'
    "$@" 2>&1
  } >"${out_dir}/${name}.txt"
  local status=$?
  printf 'exit_code=%s\n' "${status}" >>"${out_dir}/${name}.txt"
  if [ "${status}" -ne 0 ]; then
    failed=$((failed + 1))
    printf 'FAILED: %s\n' "${name}" >&2
  else
    printf 'captured: %s\n' "${name}"
  fi
}

record_optional() {
  local name="$1"
  shift
  if command -v "$1" >/dev/null; then
    record "${name}" "$@"
  fi
}

{
  printf 'environment=%s\n' "${environment}"
  printf 'captured_at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf 'hostname=%s\n' "$(hostname)"
  printf 'kernel=%s\n' "$(uname -a)"
  printf 'kubeconfig=%s\n' "${KUBECONFIG:-default}"
  printf 'ci_commit_sha=%s\n' "${CI_COMMIT_SHA:-not-running-in-ci}"
  printf 'ci_pipeline_id=%s\n' "${CI_PIPELINE_ID:-not-running-in-ci}"
} >"${out_dir}/metadata.txt"

record git-status git status --short --branch
record git-commit git rev-parse HEAD
record nodes kubectl get nodes -o wide
record pods-all kubectl get pods --all-namespaces -o wide
record workload-pods kubectl -n petclinic get pods -o wide
record workloads kubectl -n petclinic get deployment,statefulset,cronjob,service,ingress,certificate -o wide
record deployments kubectl -n petclinic get deployment petclinic -o jsonpath='{.spec.template.spec.containers[*].image}{"\n"}'
record monitoring-pods kubectl -n monitoring get pods -o wide
record certificates kubectl get certificates --all-namespaces -o wide
record helm-releases helm list --all-namespaces
record pvc kubectl get persistentvolumeclaims --all-namespaces
record events kubectl get events --all-namespaces --sort-by=.lastTimestamp

if [ -n "${health_url}" ]; then
  if [[ "${health_url}" =~ ^https?:// ]]; then
    record application-health curl --fail --silent --show-error "${health_url}"
  else
    printf 'Skipping health capture: URL must begin with http:// or https://\n' >&2
  fi
fi

if [ -n "${RESTIC_REPOSITORY:-}" ]; then
  record_optional restic-snapshots restic snapshots
fi

{
  printf '# Evidence run %s\n\n' "${environment}"
  printf -- '- Captured: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf -- '- Checks recorded: %s\n' "${checked}"
  printf -- '- Failed checks: %s\n' "${failed}"
  printf -- '- Screenshot register: docs/two-vps-showcase-plan.md\n'
} >"${out_dir}/SUMMARY.md"

if command -v sha256sum >/dev/null; then
  (cd "${out_dir}" && sha256sum ./*.txt ./*.md >SHA256SUMS)
fi

printf 'Evidence written to %s\n' "${out_dir}"
test "${failed}" -eq 0
