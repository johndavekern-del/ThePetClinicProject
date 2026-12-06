# Rollback

## Application rollback

```bash
kubectl -n petclinic rollout history deployment/petclinic
kubectl -n petclinic rollout undo deployment/petclinic
kubectl -n petclinic rollout status deployment/petclinic --timeout=300s
```

Or redeploy an earlier commit-SHA image through the GitLab pipeline. Never use a mutable branch tag.

## Database compatibility check

Before rollback, decide whether the previous application release can read the current schema. If the release included an incompatible database migration, rollback the application only after restoring the matching database backup. Document the chosen path and the data-loss window.

## Configuration rollback

Kubernetes resources are recreated from the reverted commit:

```bash
git revert <bad-commit>
git push origin <branch>
```

The normal pipeline reruns tests, scans, and verification. For production, use the protected manual production job.

## Infrastructure rollback

1. Revert the infrastructure commit.
2. Generate a new plan in GitLab.
3. Review every destructive or replacement action.
4. Apply only the saved plan.
5. Re-run Ansible and live verification.

Never manually edit a Terraform-owned VM. Manual changes make the next plan destructive and untrustworthy.

## After rollback

1. Verify trusted HTTPS and `/actuator/health`.
2. Confirm application and database pods are Ready.
3. Confirm Prometheus targets and Grafana data.
4. Run a smoke read of owners and pets.
5. Record rollback start, completion, image identities, and result.
6. Open a follow-up describing the root cause and the check that should have caught it.
