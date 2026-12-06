#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
inventory="${1:-${repo_root}/ansible/inventories/example/platform.yml}"
secrets_file="${2:-}"
extra_args=()

usage() {
  printf 'Usage: %s [inventory.yml] [secrets.yml]\n' "$0" >&2
  exit 2
}

test -f "${inventory}" || { printf 'Inventory not found: %s\n' "${inventory}" >&2; usage; }
if [ -n "${secrets_file}" ]; then
  test -f "${secrets_file}" || { printf 'Secrets file not found: %s\n' "${secrets_file}" >&2; usage; }
  extra_args+=("-e" "@${secrets_file}")
fi

if ! command -v ansible-playbook >/dev/null; then
  printf 'Installing ansible-core for the one-time controller bootstrap\n'
  if [ "$(id -u)" -eq 0 ]; then
    apt-get update
    apt-get install -y ansible-core
  else
    sudo apt-get update
    sudo apt-get install -y ansible-core
  fi
fi
hash -r

cd "${repo_root}/ansible"
export ANSIBLE_FORCE_COLOR=true

run_play() {
  local playbook="$1"
  printf '\n==> %s\n' "${playbook}"
  ansible-playbook -i "${inventory}" "playbooks/${playbook}" "${extra_args[@]}"
}

run_play controller.yml
run_play proxmox.yml
run_play network.yml
run_play services.yml

printf '\nPlatform bootstrap complete. Run bash scripts/capture-evidence.sh only after a cluster is deployed.\n'
