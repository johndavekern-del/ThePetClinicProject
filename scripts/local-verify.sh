#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${repo_root}"
mkdir -p .harness/evidence

run_job() {
  local name="$1"
  local cronjob="$2"
  local timeout="$3"
  local logfile=".harness/evidence/${name}.log"

  local timeout_seconds="${timeout%s}"
  local deadline=$((SECONDS + timeout_seconds))

  kubectl -n petclinic delete job "${name}" --ignore-not-found >/dev/null
  kubectl -n petclinic create job "${name}" --from="cronjob/${cronjob}" >/dev/null
  while [ "${SECONDS}" -lt "${deadline}" ]; do
    conditions="$(kubectl -n petclinic get job "${name}" \
      -o jsonpath='{range .status.conditions[*]}{.type}={.status} {end}' 2>/dev/null || true)"
    case "${conditions}" in
      *Complete=True*)
        kubectl -n petclinic logs "job/${name}" --tail=300 >"${logfile}"
        return 0
        ;;
      *Failed=True*)
        echo "Job ${name} failed" >&2
        kubectl -n petclinic logs "job/${name}" --tail=200 >&2 || true
        return 1
        ;;
    esac
    sleep 5
  done

  echo "Job ${name} did not finish within ${timeout}" >&2
  kubectl -n petclinic logs "job/${name}" --tail=200 >&2 || true
  return 1
}

run_job petclinic-backup-manual petclinic-backup 900s
grep -Eq 'snapshot [0-9a-f]+ saved|processed [0-9]+ files' .harness/evidence/petclinic-backup-manual.log ||
  { echo "Backup log does not show a saved restic snapshot" >&2; exit 1; }

run_job petclinic-restore-manual petclinic-restore-verify 1800s
grep -Eq 'restored_owner_count=[1-9][0-9]*' .harness/evidence/petclinic-restore-manual.log ||
  { echo "Restore log does not show a non-empty owner count" >&2; exit 1; }

{
  echo "backup_job=petclinic-backup-manual"
  echo "restore_job=petclinic-restore-manual"
  date -u +"completed_at=%Y-%m-%dT%H:%M:%SZ"
} >.harness/evidence/local-backup-restore-pass.txt

echo "Local backup and restore validation passed"
