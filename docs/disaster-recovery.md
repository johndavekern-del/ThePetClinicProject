# Disaster Recovery

## Objectives

Proposed baseline: **RPO 24 hours** and **RTO 60 minutes**. The RPO depends on the daily backup schedule; the RTO must be confirmed by an actual drill. Neither number is proven until measured.

## Recovery material

- Sealed Secrets controller private keys for each environment.
- restic repository URL and password.
- Kubernetes cluster token, kubeconfig access, and bootstrap inputs.
- Terraform state credentials and backend addresses.
- GitLab project, registry, and protected variable access.
- The exact immutable application and backup image identities.
- The encrypted off-site restic repository on Ubuntu, its separate password, and its htpasswd credentials.

Keep recovery material outside the Proxmox host where possible. A backup that exists only beside the failed server is not a disaster-recovery backup.

## Pod or container failure

1. Inspect `kubectl -n petclinic get pods`.
2. Read `kubectl describe pod` and `kubectl logs --previous`.
3. Confirm the correct image SHA and mounted secrets.
4. Let Kubernetes restart the pod; use rollout undo only when the image is at fault.
5. Verify readiness and the HTTPS health endpoint.

## Web node failure

1. Recreate the web VM through Terraform from the last reviewed plan.
2. Run Ansible `site.yml` for the environment.
3. Reinstall or verify ingress-nginx, cert-manager, Sealed Secrets, and monitoring.
4. Apply the environment overlay with the prior image SHA.
5. Verify DNS, TLS, application health, Prometheus targets, and Grafana.
6. Record duration from failure detection to verified service.

## Database node failure

1. Recreate the database VM through Terraform.
2. Join it as the `workload=database` k3s agent through Ansible.
3. Recreate the PostgreSQL StatefulSet and its local-path PVC.
4. Run the restic restore Job, then restore the selected dump into the production database under the approved destructive procedure.
5. Verify tables and application reads.
6. Record data loss window against the RPO.

## Backup node failure

1. Recreate the backup VM through Terraform and rejoin it as `workload=backup`.
2. Restore the restic repository from the off-site copy when available.
3. If no off-site copy exists, record the loss: the backup repository was inside the same failure domain.
4. Run a fresh backup and restore validation.

## Full environment loss

1. Provision all VMs with Terraform using the recorded state and reviewed plan.
2. Bootstrap with Ansible.
3. Install and verify cluster add-ons.
4. Apply the environment's SealedSecrets using the escrowed controller key material.
5. Deploy the prior verified image SHA.
6. Restore the latest available database snapshot.
7. Run the complete verification and restore drill.
8. Record total recovery time against the RTO.

## Full Proxmox-host or site loss

The Ubuntu VPS hosts the encrypted off-site restic copy. If the VPSs are independent, this allows the database to be restored after complete Proxmox-host corruption or loss. It does not provide automatic failover, and losing both VPSs or the repository passwords remains unrecoverable. Prove the off-site snapshot identity and a restore from it before recording the production DR claim.

Proxmox snapshots are never treated as backups.

## Rollback

Application rollback uses `kubectl rollout undo deployment/petclinic` or redeploys the prior immutable image through the pipeline. Confirm database-schema compatibility first. When a release contains an incompatible schema change, roll back the database from backup before starting the previous application image.

Infrastructure rollback reverts the configuration commit, runs a new plan, reviews it, and applies only the saved plan. Never edit Terraform-managed infrastructure by hand.


For every drill record:

- Date and operator.
- Scenario exercised.
- Start and end timestamps.
- Snapshot or image identity.
- Data-loss window.
- Verification performed.
- Manual corrections.
- Resulting RPO and RTO measurements.
- Follow-up actions with owners.
