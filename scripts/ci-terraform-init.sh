#!/usr/bin/env bash
set -euo pipefail

: "${TF_STATE_NAME:?TF_STATE_NAME is required}"
: "${TF_ROOT:?TF_ROOT is required}"

cd "${TF_ROOT}"

if [ -n "${CI_PROJECT_ID:-}" ] && [ -n "${CI_API_V4_URL:-}" ]; then
  base="${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/terraform/state/${TF_STATE_NAME}"
  export TF_HTTP_ADDRESS="${base}"
  export TF_HTTP_LOCK_ADDRESS="${base}/lock"
  export TF_HTTP_UNLOCK_ADDRESS="${base}/lock"
  export TF_HTTP_LOCK_METHOD="POST"
  export TF_HTTP_UNLOCK_METHOD="DELETE"
  export TF_HTTP_RETRY_WAIT_MIN="5"
  terraform init -input=false -reconfigure
elif [ -f backend.gitlab.hcl ]; then
  terraform init -input=false -reconfigure -backend-config=backend.gitlab.hcl
else
  terraform init -input=false -backend=false
fi
