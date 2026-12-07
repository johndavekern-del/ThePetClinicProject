#!/usr/bin/env bash
set -euo pipefail

: "${ENVIRONMENT:?Set ENVIRONMENT to dev or prod}"
: "${SEALED_SECRETS_CERT:?Set SEALED_SECRETS_CERT to the saved controller certificate}"
: "${PETCLINIC_DB_PASSWORD:?Set PETCLINIC_DB_PASSWORD}"
: "${PETCLINIC_DB_DSN:?Set PETCLINIC_DB_DSN}"
: "${PETCLINIC_RESTIC_PASSWORD:?Set PETCLINIC_RESTIC_PASSWORD}"
: "${PETCLINIC_RESTIC_HTTP_PASSWORD:?Set PETCLINIC_RESTIC_HTTP_PASSWORD}"
: "${PETCLINIC_RESTIC_HTTP_USER:?Set PETCLINIC_RESTIC_HTTP_USER}"
: "${GRAFANA_ADMIN_PASSWORD:?Set GRAFANA_ADMIN_PASSWORD}"
: "${GITLAB_REGISTRY_SERVER:?Set GITLAB_REGISTRY_SERVER}"
: "${GITLAB_REGISTRY_USERNAME:?Set GITLAB_REGISTRY_USERNAME}"
: "${GITLAB_REGISTRY_PASSWORD:?Set GITLAB_REGISTRY_PASSWORD}"

case "${ENVIRONMENT}" in
  dev|prod) ;;
  *) echo "ENVIRONMENT must be dev or prod" >&2; exit 2 ;;
esac

command -v kubectl >/dev/null || { echo "kubectl is required" >&2; exit 2; }
command -v kubeseal >/dev/null || { echo "kubeseal is required" >&2; exit 2; }

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out_dir="${repo_root}/k8s/overlays/${ENVIRONMENT}"
out_file="${out_dir}/sealedsecrets.yaml"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "${tmp_dir}"' EXIT
chmod 700 "${tmp_dir}"

kubectl create secret generic petclinic-db \
  --namespace petclinic \
  --from-literal=password="${PETCLINIC_DB_PASSWORD}" \
  --from-literal=dsn="${PETCLINIC_DB_DSN}" \
  --dry-run=client --output=yaml >"${tmp_dir}/db.yaml"

restic_repository="rest:http://${PETCLINIC_RESTIC_HTTP_USER}:${PETCLINIC_RESTIC_HTTP_PASSWORD}@rest-server.petclinic.svc.cluster.local:8000/petclinic/"
restic_args=(
  --from-literal=repository="${restic_repository}"
  --from-literal=password="${PETCLINIC_RESTIC_PASSWORD}"
)
if [ -n "${PETCLINIC_RESTIC_OFFSITE_REPOSITORY:-}" ]; then
  : "${PETCLINIC_RESTIC_OFFSITE_PASSWORD:?Set PETCLINIC_RESTIC_OFFSITE_PASSWORD with PETCLINIC_RESTIC_OFFSITE_REPOSITORY}"
  restic_args+=(
    --from-literal=offsite-repository="${PETCLINIC_RESTIC_OFFSITE_REPOSITORY}"
    --from-literal=offsite-password="${PETCLINIC_RESTIC_OFFSITE_PASSWORD}"
  )
fi
kubectl create secret generic petclinic-restic \
  --namespace petclinic \
  "${restic_args[@]}" \
  --dry-run=client --output=yaml >"${tmp_dir}/restic.yaml"

htpasswd_entry="$(bash "${repo_root}/scripts/htpasswd-bcrypt.sh" \
  "${PETCLINIC_RESTIC_HTTP_USER}" "${PETCLINIC_RESTIC_HTTP_PASSWORD}")"
kubectl create secret generic petclinic-restic-http \
  --namespace petclinic \
  --from-literal="htpasswd=${htpasswd_entry}" \
  --dry-run=client --output=yaml >"${tmp_dir}/restic-http.yaml"

kubectl create secret docker-registry gitlab-registry \
  --namespace petclinic \
  --docker-server="${GITLAB_REGISTRY_SERVER}" \
  --docker-username="${GITLAB_REGISTRY_USERNAME}" \
  --docker-password="${GITLAB_REGISTRY_PASSWORD}" \
  --dry-run=client --output=yaml >"${tmp_dir}/registry.yaml"

kubectl create secret generic grafana-admin \
  --namespace monitoring \
  --from-literal=admin-user=admin \
  --from-literal=admin-password="${GRAFANA_ADMIN_PASSWORD}" \
  --dry-run=client --output=yaml >"${tmp_dir}/grafana.yaml"

: >"${out_file}"
for secret in "${tmp_dir}"/*.yaml; do
  kubeseal --cert "${SEALED_SECRETS_CERT}" --format=yaml <"${secret}" >>"${out_file}"
  printf '%s\n' '---' >>"${out_file}"
done

echo "Wrote sealed secrets to ${out_file}"
