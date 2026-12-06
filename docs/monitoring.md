# Monitoring

## Installed stack

Ansible installs a pinned `kube-prometheus-stack` release into the `monitoring` namespace. Prometheus and Grafana use local-path PVCs on the web node. The stack supplies Prometheus Operator, node-exporter, kube-state-metrics, Alertmanager, and Grafana.

A separate Pushgateway Deployment receives backup and restore freshness metrics. ServiceMonitors scrape:

- PetClinic `/actuator/prometheus`.
- postgres-exporter.
- Pushgateway.
- kube-prometheus-stack's built-in cluster targets through its chart defaults.

## Dashboard

The provisioned `Pet Clinic Overview` dashboard includes:

- Application availability.
- Request rate.
- JVM heap usage.
- Pod restart count.
- PostgreSQL availability.
- PostgreSQL connections.
- PVC usage.
- Backup and restore freshness.

The dashboard JSON is at `k8s/monitoring/petclinic-overview.json` and is deployed as a labeled Grafana ConfigMap.

## Alerts

| Alert | Meaning |
|---|---|
| `PetClinicApplicationDown` | Application target absent or down for five minutes |
| `PetClinicPostgresDown` | PostgreSQL exporter target absent or down |
| `PetClinicPodRestartLoop` | More than three restarts in fifteen minutes |
| `PetClinicNodeNotReady` | A node reports NotReady |
| `PetClinicPvcNearlyFull` | Any PetClinic or monitoring PVC exceeds 85 percent |
| `PetClinicCertificateExpiring` | A certificate expires within fourteen days |
| `PetClinicBackupStale` | No backup success within 36 hours |
| `PetClinicRestoreValidationStale` | No successful restore validation in eight days |

Set `PET_CLINIC_ALERT_WEBHOOK_URL` to the approved receiver. Without a receiver, Alertmanager has only a null route and alerts are visible in its UI only.

## Verification

```bash
kubectl -n monitoring get pods
kubectl -n monitoring port-forward service/monitoring-kube-prometheus-prometheus 9090:9090
kubectl -n monitoring port-forward service/monitoring-grafana 3000:80
```

Check Prometheus **Status > Targets**, confirm application and PostgreSQL targets are UP, and open the Pet Clinic Overview dashboard. Port-forwarding is an operator action and does not change public exposure.

## Testing an alert

1. Scale the application Deployment to zero in development.
2. Wait for `PetClinicApplicationDown` to reach firing.
3. Confirm delivery to the approved receiver.
4. Restore the Deployment and confirm resolution.
5. Record the test in the environment log.
