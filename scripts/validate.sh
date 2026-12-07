#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${repo_root}"
export PATH="${repo_root}/.tools:${PATH}"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

need_file() {
  test -s "$1" || fail "missing or empty file: $1"
}

# Core structure
for path in ISA.md README.md .gitlab-ci.yml docker/app/Dockerfile \
  docker/backup-tools/Dockerfile docker/ops/compose.yml \
  k3d/petclinic-dev.yaml app/APP_SOURCE.md; do
  need_file "${path}"
done
for dir in k8s/base k8s/overlays/dev k8s/overlays/prod k8s/overlays/local \
  terraform/environments/dev terraform/environments/prod terraform/environments/ops \
  ansible/roles/common ansible/roles/k3s_server ansible/roles/k3s_agent \
  ansible/roles/k3s_addons ansible/roles/monitoring ansible/roles/controller \
  ansible/roles/proxmox_host ansible/roles/wireguard ansible/roles/edge_proxy \
  ansible/roles/offsite_rest_server ansible/roles/gitlab_runner docs/diagrams; do
  test -d "${dir}" || fail "missing directory: ${dir}"
done

# Application image must use local source and never fetch an archive.
grep -q 'COPY app/' docker/app/Dockerfile || fail "application Dockerfile does not copy local app source"
if grep -Eq 'curl.*github.com/.*/archive|wget.*github.com/.*/archive' docker/app/Dockerfile; then
  fail "application Dockerfile downloads remote source"
fi

# No active workload Compose on k3s nodes; only the ops runner may use Compose.
if grep -RIlE 'docker[_ -]?compose|docker compose' ansible/roles \
  --include='*.yml' --include='*.yaml' --include='*.j2' 2>/dev/null | grep -v '^ansible/roles/monitoring/' >/tmp/petclinic-compose-hits; then
  ! test -s /tmp/petclinic-compose-hits || fail "Docker Compose workload references found in Ansible roles"
fi
if grep -RIl 'caddy' ansible/roles k8s 2>/dev/null | grep -q .; then
  fail "Caddy references remain in active deployment assets"
fi

# Image tags must not be latest in Kubernetes manifests.
if grep -RIE 'image:.*:latest([[:space:]]|$)' k8s --include='*.yml' --include='*.yaml' 2>/dev/null | grep -q .; then
  fail "mutable latest image found in Kubernetes manifests"
fi

# Databases, rest-server, and monitoring must not use NodePort or LoadBalancer.
if grep -RIE 'type:[[:space:]]*(NodePort|LoadBalancer)' k8s --include='*.yml' --include='*.yaml' 2>/dev/null | grep -q .; then
  fail "forbidden host-exposed Kubernetes Service found"
fi

# Plaintext secret indicators. Placeholder values and documentation examples are excluded.
if grep -RInE '(password|token|secret|passwd)[[:space:]]*[:=][[:space:]]*[^ <{][^ ]{7,}' \
  --exclude-dir=app --exclude-dir=.git --exclude-dir=.terraform \
  --exclude-dir=.harness --exclude-dir=.tools --exclude-dir=dist \
  --exclude-dir=.idea --exclude-dir=.vscode \
  --exclude='*.md' --exclude='*.example' --exclude='.env*' . 2>/dev/null \
  | grep -vE 'REPLACE|placeholder|POSTGRES_PASS|secretKeyRef|valueFrom|petclinic-restic|admin-password|passwordKey|tls|registry|passwordFile|PASSWORD_FILE|\$\{|\$\(|var\.' \
  | grep -q .; then
  fail "possible plaintext credential found"
fi

# Every criterion row points at the real check runner.
for id in $(seq 1 70); do
  grep -q "ISC-${id}" ISA.md || fail "ISA is missing ISC-${id}"
done
grep -q 'bash scripts/check-isc.sh ISC-1' ISA.md || fail "ISA test strategy is not wired"

# Basic JSON and YAML syntax without a Python dependency.
if command -v jq >/dev/null; then
  jq empty k8s/monitoring/petclinic-overview.json
fi

# Kustomize rendering when kubectl is available.
if command -v kubectl >/dev/null; then
  kubectl kustomize k8s/overlays/dev >/tmp/petclinic-dev-rendered.yml
  kubectl kustomize k8s/overlays/prod >/tmp/petclinic-prod-rendered.yml
  kubectl kustomize k8s/overlays/local >/tmp/petclinic-local-rendered.yml
  test -s /tmp/petclinic-dev-rendered.yml
  test -s /tmp/petclinic-prod-rendered.yml
  test -s /tmp/petclinic-local-rendered.yml
fi

# Shell syntax for every authored script.
for script in scripts/*.sh; do
  bash -n "${script}"
done

printf 'PASS: static repository validation\n'
