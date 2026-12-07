# Backup and Restore

## Daily backup

The `petclinic-backup` CronJob runs at 02:30 UTC with `concurrencyPolicy: Forbid`.

1. `pg_dump --format=custom` writes `/work/petclinic.dump`.
2. The script fails if the dump is empty.
3. restic initializes the repository when absent.
4. restic uploads the dump through the authenticated rest-server; its cache and temporary packs use the writable `/work` emptyDir because the container root is read-only.
5. retention keeps 7 daily, 4 weekly, and 6 monthly snapshots with prune.
6. Pushgateway receives `petclinic_backup_last_success_timestamp_seconds`.

rest-server stores data on a local-path PVC on the backup node. The bucket is encrypted client-side by restic. The HTTP password and restic password are separate secrets, and the HTTP entry is a bcrypt htpasswd line because rest-server rejects Apache `$apr1$` entries.

## Off-site encrypted copy

When `offsite-repository` and `offsite-password` exist in `petclinic-restic`, the backup Job initializes the Ubuntu repository if needed and runs `restic copy --from-repo` after the primary upload. The destination listens only on the controller's WireGuard address and is authenticated with separate htpasswd credentials.

The copy is client-side encrypted and retains the snapshot identity. Confirm the same snapshot ID appears in both repositories before treating the off-site copy as successful. This protects against loss of the Proxmox host but not against loss of both VPSs or loss of the necessary repository passwords.

## Restore validation

`petclinic-restore-verify` runs weekly. It performs a real recovery rather than checking only file metadata:

1. Restore the latest restic snapshot into the job's emptyDir.
2. Find the non-empty custom-format dump.
3. `initdb` a disposable PostgreSQL instance under `/work`.
4. Start PostgreSQL on a Unix socket with no network listener.
5. Create `petclinic_restore`.
6. Run `pg_restore --exit-on-error`.
7. Query `SELECT count(*) FROM owners`.
8. Stop PostgreSQL and report success to Pushgateway.

The on-demand `petclinic-restore-onsite` Job uses the same script.

## Manual backup

```bash
ansible-playbook -i ansible/inventories/generated/inventory.yml playbooks/backup-now.yml
```

## Manual restore drill

```bash
ansible-playbook -i ansible/inventories/generated/inventory.yml playbooks/restore-check.yml
```

Record start time, completion time, snapshot identity, row-count result, and any manual corrections. Add the result to the environment evidence record.

## Production database restore

A production restore into the live cluster is a separate destructive operation requiring explicit approval. Use this sequence:

1. Scale the application to zero.
2. Take a final safety backup when the database is still readable.
3. Restore the selected dump into a new database or replace the StatefulSet data volume under the approved runbook.
4. Verify schema, `owners`, `pets`, `vets`, and one application read path.
5. Scale the application back and run health checks.
6. Record RPO and RTO outcomes.

## Recovery material

- Primary restic repository password.
- Off-site restic repository password.
- Primary and off-site rest-server HTTP credentials.
- Sealed Secrets controller private keys.
- Kubernetes cluster token and kubeconfig recovery access.
- Terraform state credentials.
- Exact commit SHAs and image identities.
- This runbook and the current contact list.

## Retention and failure domain

The primary backup VM is separate from application and database VMs but resides in the same Proxmox environment. The optional Ubuntu off-site copy protects the data against Proxmox-host loss when the two VPSs are genuinely independent. It does not restore service automatically and does not make the platform highly available.
