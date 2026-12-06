#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${repo_root}"

if [ -f .harness/port-forward.pid ]; then
  kill "$(cat .harness/port-forward.pid)" 2>/dev/null || true
  rm -f .harness/port-forward.pid
fi

if [ -f .harness/launched-cluster ]; then
  k3d cluster delete petclinic-dev
  rm -f .harness/launched-cluster
else
  echo "Leaving petclinic-dev in place because this harness did not create it."
fi
