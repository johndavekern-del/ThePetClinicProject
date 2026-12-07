#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "usage: htpasswd-bcrypt.sh USER PASSWORD" >&2
  exit 2
fi

user="$1"
password="$2"

# rest-server 0.13 rejects Apache's $apr1$ hashes as invalid entries.
# Generate bcrypt, using the local Apache tool when present and the pinned
# httpd image otherwise (the controller and local harness both provide Docker).
if command -v htpasswd >/dev/null 2>&1; then
  htpasswd -nbB "${user}" "${password}" | tr -d '\r'
elif command -v docker >/dev/null 2>&1; then
  docker run --rm httpd:2.4-alpine htpasswd -nbB "${user}" "${password}" | tr -d '\r'
else
  echo "htpasswd or Docker is required to hash the rest-server credential" >&2
  exit 2
fi
