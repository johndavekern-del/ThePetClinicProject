#!/usr/bin/env sh
set -eu

repo_root="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
cd "${repo_root}"
mkdir -p dist

pandoc \
  --from=gfm \
  --standalone \
  --toc \
  --number-sections \
  --resource-path=.:docs \
  --css=docs/print.css \
  --metadata title="Pet Clinic V1 Platform" \
  --metadata author="Pet Clinic Platform Team" \
  README.md \
  docs/architecture.md \
  docs/environments.md \
  docs/deployment-guide.md \
  docs/testing.md \
  docs/security.md \
  docs/monitoring.md \
  docs/backup-restore.md \
  docs/disaster-recovery.md \
  docs/rollback.md \
  docs/requirements-traceability.md \
  docs/two-vps-showcase-plan.md \
  --output=dist/pet-clinic-platform.html

pandoc \
  --from=gfm \
  --standalone \
  --toc \
  --number-sections \
  --resource-path=.:docs \
  --pdf-engine=xelatex \
  --metadata title="Pet Clinic V1 Platform" \
  --metadata author="Pet Clinic Platform Team" \
  README.md \
  docs/architecture.md \
  docs/environments.md \
  docs/deployment-guide.md \
  docs/testing.md \
  docs/security.md \
  docs/monitoring.md \
  docs/backup-restore.md \
  docs/disaster-recovery.md \
  docs/rollback.md \
  docs/requirements-traceability.md \
  docs/two-vps-showcase-plan.md \
  --output=dist/pet-clinic-platform.pdf
