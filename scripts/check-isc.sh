#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${repo_root}"
export PATH="${repo_root}/.tools:${PATH}"

fail() {
  printf '%s: FAIL: %s\n' "${isc:-ISC}" "$*" >&2
  exit 1
}

pass() {
  printf '%s: PASS: %s\n' "${isc}" "$*"
}

file_nonempty() {
  test -s "$1" || fail "missing or empty $1"
}

grep_file() {
  grep -q -- "$2" "$1" || fail "expected '$2' in $1"
}

isc="${1:-}"
test -n "${isc}" || fail "usage: check-isc.sh ISC-N"

case "${isc}" in
  ISC-1)
    if grep -RIlE 'docker[_ -]?compose|docker compose' ansible/roles \
      --include='*.yml' --include='*.yaml' --include='*.j2' 2>/dev/null | grep -q .; then
      fail "Compose workload references remain under ansible/roles"
    fi
    if grep -RIl 'caddy' k8s ansible/roles 2>/dev/null | grep -q .; then
      fail "Caddy remains in active deployment assets"
    fi
    pass "Kubernetes is the only active workload runtime"
    ;;
  ISC-2)
    count="$(grep -Rho 'role[[:space:]]*=[[:space:]]*"\(web\|database\|backup\)"' terraform/environments/dev/main.tf terraform/environments/prod/main.tf | wc -l | tr -d ' ')"
    test "${count}" -eq 6 || fail "expected six workload roles, found ${count}"
    grep -q 'ops-petclinic-runner' terraform/environments/ops/main.tf || fail "runner VM missing"
    pass "seven-VM topology is represented"
    ;;
  ISC-3)
    bash scripts/validate.sh >/dev/null
    pass "repository secret scan passed"
    ;;
  ISC-4)
    for role in common k3s_server k3s_agent k3s_addons monitoring; do
      if grep -RIlE 'geerlingguy.docker|docker-ce|docker.io|community.docker' "ansible/roles/${role}" 2>/dev/null | grep -q .; then
        fail "Docker installation or modules found in k3s role ${role}"
      fi
    done
    pass "k3s roles contain no Docker workload install"
    ;;
  ISC-5)
    grep_file app/APP_SOURCE.md '500158f732419217507c7656904b8e6aa1bcc0d6'
    file_nonempty app/pom.xml
    test -d app/src/test/java || fail "application tests missing"
    pass "pinned app source is present"
    ;;
  ISC-6)
    (cd app && ./mvnw --batch-mode --no-transfer-progress test)
    pass "Maven unit tests passed"
    ;;
  ISC-7)
    grep -q 'testcontainers-postgresql' app/pom.xml || fail "PostgreSQL Testcontainers dependency missing"
    grep -q 'PostgreSQLContainer' app/src/test/java/org/springframework/samples/petclinic/PostgresIntegrationTests.java || fail "PostgreSQL integration test missing"
    if grep -q 'spring-boot-docker-compose' app/pom.xml; then fail "Compose-backed integration tests remain"; fi
    pass "PostgreSQL integration test is wired"
    ;;
  ISC-8)
    grep_file app/src/main/resources/application.properties 'management.endpoints.web.exposure.include=health,info,prometheus'
    grep_file app/src/main/resources/application.properties 'management.endpoint.health.probes.enabled=true'
    grep_file app/src/main/resources/application.properties 'management.endpoint.health.group.readiness.include=readinessState,db'
    pass "metrics and probe endpoints configured"
    ;;
  ISC-9)
    grep_file app/src/main/resources/application-postgres.properties '${POSTGRES_URL:'
    grep_file app/src/main/resources/application-postgres.properties '${POSTGRES_USER:'
    grep_file app/src/main/resources/application-postgres.properties '${POSTGRES_PASS:'
    grep_file k8s/base/app-deployment.yml 'secretKeyRef'
    pass "database runtime configuration is environment/secret sourced"
    ;;
  ISC-10)
    grep_file docker/app/Dockerfile 'COPY app/'
    if grep -Eq 'curl.*github.com/.*/archive|wget.*github.com/.*/archive' docker/app/Dockerfile; then fail "remote archive download found"; fi
    pass "Docker build uses local source"
    ;;
  ISC-11)
    grep_file docker/app/Dockerfile 'USER 10001:10001'
    grep_file docker/app/Dockerfile 'HEALTHCHECK'
    grep_file k8s/base/app-deployment.yml 'readOnlyRootFilesystem: true'
    grep_file k8s/base/app-deployment.yml 'drop: \["ALL"\]'
    pass "runtime security contract present"
    ;;
  ISC-12)
    for pkg in restic postgresql16 postgresql16-client curl; do grep_file docker/backup-tools/Dockerfile "${pkg}"; done
    grep_file docker/backup-tools/Dockerfile 'USER 10002:10002'
    pass "backup image contract present"
    ;;
  ISC-13)
    command -v docker >/dev/null || fail "Docker unavailable"
    docker build --pull -f docker/app/Dockerfile -t petclinic/app:local .
    docker build --pull -f docker/backup-tools/Dockerfile -t petclinic/backup-tools:local docker/backup-tools
    if command -v trivy >/dev/null; then
      trivy image --severity HIGH,CRITICAL --exit-code 1 petclinic/app:local
      trivy image --severity HIGH,CRITICAL --exit-code 1 petclinic/backup-tools:local
    else
      fail "Trivy unavailable; image vulnerability gate not proven"
    fi
    pass "images built and scanned"
    ;;
  ISC-14)
    ! grep -RIE 'image:.*:latest([[:space:]]|$)' k8s --include='*.yml' --include='*.yaml' | grep -q .
    pass "no mutable latest image"
    ;;
  ISC-15)
    for token in 'kind: Deployment' 'kind: Service' 'kind: ConfigMap' 'kind: ServiceAccount' 'kind: Role' 'kind: RoleBinding'; do
      grep -Rq "${token}" k8s/base || fail "missing ${token}"
    done
    pass "core application resources exist"
    ;;
  ISC-16)
    grep_file k8s/base/postgres.yml 'kind: StatefulSet'
    grep_file k8s/base/postgres.yml 'volumeClaimTemplates:'
    grep_file k8s/base/postgres.yml 'clusterIP: None'
    pass "PostgreSQL stateful storage and service exist"
    ;;
  ISC-17)
    for token in 'startupProbe:' 'readinessProbe:' 'livenessProbe:' 'requests:' 'limits:' 'seccompProfile:' 'runAsNonRoot: true'; do
      grep_file k8s/base/app-deployment.yml "${token}"
    done
    pass "pod security and probes exist"
    ;;
  ISC-18)
    grep_file k8s/base/app-rbac.yml 'automountServiceAccountToken: false'
    grep_file k8s/base/app-deployment.yml 'automountServiceAccountToken: false'
    if grep -q '\*' k8s/base/app-rbac.yml; then fail "wildcard RBAC found"; fi
    pass "RBAC is restricted"
    ;;

  ISC-19)
    grep_file k8s/base/network-policies.yml 'kind: NetworkPolicy'
    grep_file k8s/base/network-policies.yml 'allow-postgres'
    grep_file k8s/base/network-policies.yml 'allow-rest-server'
    pass "network policies exist"
    ;;
  ISC-20)
    grep_file ansible/roles/k3s_addons/files/ingress-nginx-values.yml 'hostNetwork: true'
    grep_file ansible/roles/k3s_addons/files/ingress-nginx-values.yml 'workload: web'
    grep_file k8s/base/ingress.yml 'kind: Ingress'
    grep_file k8s/base/ingress.yml 'cert-manager.io/cluster-issuer'
    pass "ingress exposure and TLS exist"
    ;;
  ISC-21)
    file_nonempty k8s/bootstrap/secret-contract.md
    file_nonempty scripts/seal-secrets.sh
    grep_file k8s/bootstrap/secret-contract.md 'SealedSecret'
    pass "SealedSecret workflow exists"
    ;;
  ISC-22)
    grep_file k8s/base/backup-cronjob.yml 'kind: CronJob'
    grep_file k8s/base/restore-cronjob.yml 'restore-verify.sh'
    grep_file k8s/base/restore-job.yml 'kind: Job'
    grep_file k8s/base/rest-server.yml 'kind: Deployment'
    grep_file k8s/base/postgres.yml 'postgres-exporter'
    grep_file k8s/monitoring/pushgateway.yml 'kind: Deployment'
    pass "backup, restore, exporter, and Pushgateway resources exist"
    ;;
  ISC-23)
    if grep -RIE 'type:[[:space:]]*(NodePort|LoadBalancer)' k8s --include='*.yml' --include='*.yaml' | grep -q .; then fail "host-exposed service found"; fi
    pass "no NodePort or LoadBalancer services"
    ;;
  ISC-24)
    grep_file k8s/overlays/dev/kustomization.yml 'value: 1'
    grep_file k8s/overlays/prod/kustomization.yml 'value: 2'
    grep_file k8s/overlays/dev/kustomization.yml 'letsencrypt-prod'
    grep_file k8s/overlays/prod/kustomization.yml 'letsencrypt-prod'
    grep_file k8s/overlays/prod/kustomization.yml 'value: 30Gi'
    pass "overlay environment differences exist"
    ;;
  ISC-25)
    kubectl kustomize k8s/overlays/dev >/dev/null
    kubectl kustomize k8s/overlays/prod >/dev/null
    pass "dev and prod overlays render"
    ;;
  ISC-26)
    command -v kubeconform >/dev/null || fail "kubeconform is not installed"
    command -v kube-linter >/dev/null || fail "kube-linter is not installed"
    kubectl kustomize k8s/overlays/dev | kubeconform -strict -summary
    kubectl kustomize k8s/overlays/prod | kubeconform -strict -summary
    kube-linter lint k8s/base
    pass "rendered manifests pass schema and lint checks"
    ;;
  ISC-27)
    for path in k8s/bootstrap/cluster-issuers.yml k8s/bootstrap/secret-contract.md scripts/seal-secrets.sh k8s/base/namespace.yml; do file_nonempty "${path}"; done
    pass "bootstrap assets exist"
    ;;
  ISC-28)
    for root in terraform/environments/dev terraform/environments/prod terraform/environments/ops; do
      for file in main.tf variables.tf versions.tf; do file_nonempty "${root}/${file}"; done
    done
    file_nonempty terraform/modules/proxmox-vm/main.tf
    pass "Terraform roots and module exist"
    ;;
  ISC-29)
    for root in dev prod; do
      for role in web database backup; do grep -q "role[[:space:]]*=[[:space:]]*\"${role}\"" "terraform/environments/${root}/main.tf" || fail "${root} lacks ${role}"; done
    done
    grep_file terraform/environments/dev/terraform.tfvars.example 'vlan_id              = 20'
    grep_file terraform/environments/prod/terraform.tfvars.example 'vlan_id              = 30'
    pass "dev/prod VM definitions are complete"
    ;;
  ISC-30)
    terraform fmt -check -recursive terraform
    for root in terraform/environments/dev terraform/environments/prod terraform/environments/ops; do
      (cd "${root}" && terraform init -backend=false -input=false >/dev/null && terraform validate >/dev/null) || fail "validation failed in ${root}"
    done
    pass "Terraform format and validation pass"
    ;;
  ISC-31)
    for root in terraform/environments/dev terraform/environments/prod terraform/environments/ops; do
      grep_file "${root}/versions.tf" 'backend "http" {}'
      file_nonempty "${root}/backend.gitlab.hcl.example"
    done
    pass "remote HTTP backends are configured"
    ;;

  ISC-32)
    for token in 'output "ansible_inventory"' 'output "vms"' 'output "control_plane_endpoint"' 'output "runner_ipv4_address"'; do
      rg -q "${token}" terraform/environments || fail "missing ${token}"
    done
    pass "Terraform outputs provide inventory and endpoints"
    ;;
  ISC-33)
    for role in common k3s_server k3s_agent k3s_addons monitoring controller proxmox_host wireguard edge_proxy offsite_rest_server gitlab_runner; do
      test -d "ansible/roles/${role}" || fail "missing role ${role}"
    done
    pass "required Ansible roles exist"
    ;;
  ISC-34)
    grep_file ansible/playbooks/site.yml 'role: k3s_server'
    grep_file ansible/playbooks/site.yml 'role: k3s_agent'
    ! grep -q 'role: docker\|docker_compose' ansible/playbooks/site.yml || fail "Docker workload play remains"
    pass "site play uses k3s roles only"
    ;;
  ISC-35)
    grep_file ansible/roles/common/tasks/main.yml 'pet_clinic_k3s_api_port'
    grep_file ansible/roles/common/tasks/main.yml 'pet_clinic_kubelet_port'
    grep_file ansible/roles/common/tasks/main.yml 'pet_clinic_vxlan_port'
    ! grep -q 'port: "5432"' ansible/roles/common/tasks/main.yml || fail "PostgreSQL exposed on host firewall"
    pass "host firewall is limited"
    ;;
  ISC-36)
    command -v ansible-playbook >/dev/null || fail "ansible-playbook unavailable"
    (cd ansible && ansible-galaxy collection install -r requirements.yml -p .ansible/collections >/dev/null)
    (cd ansible && ansible-playbook -i inventories/example/inventory.yml playbooks/site.yml --syntax-check >/dev/null)
    (cd ansible && ansible-playbook -i inventories/example/inventory.yml playbooks/verify.yml --syntax-check >/dev/null)
    (cd ansible && ansible-playbook -i inventories/example/platform.yml playbooks/controller.yml --syntax-check >/dev/null)
    (cd ansible && ansible-playbook -i inventories/example/platform.yml playbooks/proxmox.yml --syntax-check >/dev/null)
    (cd ansible && ansible-playbook -i inventories/example/platform.yml playbooks/network.yml --syntax-check >/dev/null)
    (cd ansible && ansible-playbook -i inventories/example/platform.yml playbooks/services.yml --syntax-check >/dev/null)
    command -v ansible-lint >/dev/null || fail "ansible-lint unavailable"
    (cd ansible && ansible-lint .)
    pass "Ansible syntax and lint pass"
    ;;
  ISC-37)
    grep_file ansible/roles/k3s_server/templates/config.yml.j2 'traefik'
    grep_file ansible/roles/k3s_server/templates/config.yml.j2 'servicelb'
    grep_file ansible/roles/k3s_addons/files/ingress-nginx-values.yml 'hostNetwork: true'
    pass "k3s and ingress exposure model is approved"
    ;;
  ISC-38)
    for stage in validate test build security infrastructure deploy-dev verify-dev deploy-prod verify-prod docs; do grep -q "  - ${stage}" .gitlab-ci.yml || fail "missing stage ${stage}"; done
    pass "pipeline stages exist"
    ;;
  ISC-39)
    grep_file .gitlab-ci.yml 'if: $CI_COMMIT_BRANCH == "dev"'
    grep_file .gitlab-ci.yml 'if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH'
    grep_file .gitlab-ci.yml 'when: manual'
    grep_file .gitlab-ci.yml 'name: production/petclinic'
    pass "delivery branch and approval rules exist"
    ;;
  ISC-40)
    grep_file .gitlab-ci.yml 'tfplan'
    grep_file .gitlab-ci.yml 'CI_COMMIT_SHA'
    grep_file .gitlab-ci.yml 'rollout status'
    pass "immutable deployment, saved plan, and rollout verification exist"
    ;;
  ISC-41)
    for token in 'trivy' 'dependency-check' 'gitleaks' 'hadolint' 'kubeconform' 'kube-linter'; do grep -q "${token}" .gitlab-ci.yml || fail "missing security control ${token}"; done
    pass "security scan controls exist"
    ;;
  ISC-42)
    ! grep -q 'StrictHostKeyChecking=no' .gitlab-ci.yml || fail "SSH verification disabled"
    ! grep -q 'echo "\$CI_REGISTRY_PASSWORD"' .gitlab-ci.yml || fail "registry password echoed"
    pass "SSH verification and secret handling are controlled"
    ;;
  ISC-43)
    file_nonempty ansible/roles/monitoring/templates/values.yml.j2
    file_nonempty k8s/monitoring/servicemonitors.yml
    file_nonempty ansible/roles/monitoring/defaults/main.yml
    pass "monitoring chart and ServiceMonitors exist"
    ;;
  ISC-44)
    for title in 'Application availability' 'JVM heap used' 'Pod restarts' 'PostgreSQL availability' 'PVC usage' 'Backup and restore freshness'; do grep -q "${title}" k8s/monitoring/petclinic-overview.json || fail "dashboard missing ${title}"; done
    pass "Grafana dashboard covers required health"
    ;;
  ISC-45)
    for alert in PetClinicApplicationDown PetClinicPostgresDown PetClinicPodRestartLoop PetClinicNodeNotReady PetClinicPvcNearlyFull PetClinicCertificateExpiring PetClinicBackupStale; do grep -q "${alert}" k8s/monitoring/alerts.yml || fail "missing alert ${alert}"; done
    pass "alert rules cover required failure classes"
    ;;

  ISC-46)
    grep_file ansible/roles/monitoring/templates/values.yml.j2 'existingSecret: grafana-admin'
    grep_file ansible/roles/monitoring/templates/values.yml.j2 'whitelist-source-range'
    ! grep -RIE 'type:[[:space:]]*(NodePort|LoadBalancer)' k8s/monitoring | grep -q .
    pass "monitoring authentication and access restrictions exist"
    ;;
  ISC-47)
    for token in 'pg_dump' 'restic backup' '--keep-daily' 'pushgateway' 'test -s'; do grep -q -- "${token}" k8s/base/configmap.yml || fail "backup script missing ${token}"; done
    pass "backup job implements dump, encryption, retention, and freshness"
    ;;
  ISC-48)
    for token in 'restic restore' 'initdb' 'pg_restore' 'SELECT count(*) FROM owners' 'pg_ctl'; do grep -q -- "${token}" k8s/base/configmap.yml || fail "restore script missing ${token}"; done
    pass "restore validation performs a real logical restore"
    ;;
  ISC-49)
    file_nonempty docs/disaster-recovery.md
    for heading in 'Web node' 'Database node' 'Full environment' 'Rollback' 'RPO' 'RTO'; do grep -qi "${heading}" docs/disaster-recovery.md || fail "DR document missing ${heading}"; done
    pass "recovery runbooks exist"
    ;;
  ISC-50)
    for token in 'Sealed Secrets' 'restic' 'cluster token' 'off-site'; do grep -qi "${token}" docs/disaster-recovery.md || fail "recovery material missing ${token}"; done
    pass "recovery material and off-site limitation documented"
    ;;
  ISC-51)
    file_nonempty k3d/petclinic-dev.yaml
    for script in scripts/local-up.sh scripts/local-ready.sh scripts/local-down.sh; do file_nonempty "${script}"; done
    pass "local k3d harness assets exist"
    ;;
  ISC-52)
    test -s .harness/evidence/local-pass.txt || fail "no recorded full local harness pass"
    pass "full local harness pass is recorded"
    ;;
  ISC-53)
    count="$(find docs/diagrams -maxdepth 1 -type f -name '*.svg' -size +200c | wc -l | tr -d ' ')"
    test "${count}" -eq 5 || fail "expected five non-empty SVGs, found ${count}"
    pass "five architecture drawings exist"
    ;;
  ISC-54)
    for path in README.md docs/architecture.md docs/environments.md docs/deployment-guide.md docs/testing.md docs/security.md docs/monitoring.md docs/backup-restore.md docs/disaster-recovery.md docs/rollback.md docs/requirements-traceability.md docs/two-vps-showcase-plan.md; do file_nonempty "${path}"; done
    pass "required documentation set exists"
    ;;
  ISC-55)
    bash scripts/validate.sh >/dev/null
    pass "Compose and Caddy are not active workload deployment paths"
    ;;
  ISC-56)
    bash scripts/validate.sh
    pass "static repository validation passed"
    ;;
  ISC-57|ISC-58|ISC-59|ISC-60|ISC-61|ISC-62)
    fail "requires live Proxmox, GitLab, DNS, credentials, and operator evidence"
    ;;
  ISC-63)
    for path in ansible/roles/controller/tasks/main.yml ansible/roles/controller/defaults/main.yml \
      ansible/roles/gitlab_runner/tasks/main.yml ansible/playbooks/controller.yml; do
      file_nonempty "${path}"
    done
    for token in pet_clinic_terraform_version pet_clinic_kubectl_version pet_clinic_helm_version pet_clinic_kustomize_version pet_clinic_kubeseal_version; do
      grep -q "${token}" ansible/roles/controller/defaults/main.yml || fail "controller pin missing ${token}"
    done
    pass "Ubuntu controller automation exists"
    ;;
  ISC-64)
    for path in ansible/roles/proxmox_host/tasks/main.yml ansible/roles/proxmox_host/defaults/main.yml ansible/playbooks/proxmox.yml; do
      file_nonempty "${path}"
    done
    for token in '/dev/kvm' 'pvesh create /pools' 'qm template' 'terraform-prov@pve'; do
      grep -Rq -- "${token}" ansible/roles/proxmox_host || fail "Proxmox preparation missing ${token}"
    done
    pass "Proxmox preparation automation exists"
    ;;
  ISC-65)
    for path in ansible/roles/wireguard/tasks/main.yml ansible/roles/wireguard/tasks/configure.yml \
      ansible/roles/wireguard/templates/wg0.conf.j2 ansible/playbooks/network.yml; do
      file_nonempty "${path}"
    done
    grep_file ansible/playbooks/network.yml 'pet_clinic_pve_development_network'
    grep_file ansible/playbooks/network.yml 'pet_clinic_pve_production_network'
    grep_file ansible/roles/wireguard/tasks/main.yml 'wg genkey'
    pass "WireGuard private path is automated"
    ;;
  ISC-66)
    file_nonempty ansible/roles/edge_proxy/templates/haproxy.cfg.j2
    grep_file ansible/roles/edge_proxy/templates/haproxy.cfg.j2 'req_ssl_sni'
    grep_file ansible/roles/edge_proxy/templates/haproxy.cfg.j2 'mode tcp'
    grep_file ansible/roles/edge_proxy/templates/haproxy.cfg.j2 'dev_web_https'
    grep_file ansible/roles/edge_proxy/templates/haproxy.cfg.j2 'prod_web_https'
    pass "edge host and SNI routing exists"
    ;;
  ISC-67)
    grep_file k8s/base/configmap.yml 'copy --from-repo'
    grep_file k8s/base/configmap.yml 'RESTIC_REPOSITORY_OFFSITE'
    grep_file k8s/base/backup-cronjob.yml 'offsite-repository'
    file_nonempty ansible/roles/offsite_rest_server/tasks/main.yml
    file_nonempty ansible/roles/offsite_rest_server/templates/rest-server.service.j2
    grep_file scripts/seal-secrets.sh 'PETCLINIC_RESTIC_OFFSITE_REPOSITORY'
    pass "encrypted off-site backup path exists"
    ;;
  ISC-68)
    file_nonempty scripts/capture-evidence.sh
    file_nonempty docs/two-vps-showcase-plan.md
    grep_file docs/two-vps-showcase-plan.md 'S15A-dev-https.png'
    grep_file docs/two-vps-showcase-plan.md 'S22-restore-proof.png'
    pass "redacted evidence collection and screenshot register exist"
    ;;
  ISC-69)
    grep -q -- '- docker' .gitlab-ci.yml || fail "docker runner tag missing"
    grep -q -- '- infra' .gitlab-ci.yml || fail "infra runner tag missing"
    grep_file .gitlab-ci.yml 'stage: bootstrap-dev'
    grep_file .gitlab-ci.yml 'stage: bootstrap-prod'
    pass "runner routing and bootstrap ordering exist"
    ;;
  ISC-70)
    grep_file ansible/roles/k3s_server/templates/config.yml.j2 'flannel-backend: none'
    grep_file ansible/roles/k3s_server/templates/config.yml.j2 'disable-network-policy: true'
    grep_file k3d/petclinic-dev.yaml '--flannel-backend=none'
    grep_file k3d/petclinic-dev.yaml '--disable-network-policy'
    grep_file ansible/roles/k3s_addons/tasks/main.yml 'chart_ref: cilium/cilium'
    grep_file ansible/roles/k3s_addons/tasks/main.yml 'daemonset/cilium'
    grep_file k8s/cilium/values.yml 'kubeProxyReplacement: false'
    grep_file k8s/cilium/values.yml 'clusterPoolIPv4PodCIDRList'
    grep_file scripts/local-up.sh 'helm upgrade --install cilium'
    pass "Cilium CNI and policy engine replace flannel and kube-router"
    ;;
  *) fail "unknown criterion" ;;
esac
