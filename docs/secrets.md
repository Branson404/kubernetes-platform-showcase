# Secrets

No credential is stored in this repository. Anything secret is created in the cluster by hand (or by your own secret manager) before the chart that needs it is installed.

| What | Secret | Created by | Used by |
| --- | --- | --- | --- |
| Elasticsearch `elastic` password | `elasticsearch-master-credentials` (key `password`) | the Elasticsearch chart itself | Filebeat (`elk/filebeat-values.yaml`) |
| S3 snapshot keys (optional) | `elasticsearch-s3-credentials` | you, from `elk/elasticsearch-s3-credentials.example.yaml`, before `make logging S3=1` | Elasticsearch keystore (`elk/es-values-s3.yaml`, only with `S3=1`) |
| Grafana SMTP login (optional) | `grafana-smtp` (keys `GF_SMTP_USER`, `GF_SMTP_PASSWORD`) | you, before `make monitoring SMTP=1` | Grafana (`prometheus-grafana/grafana-smtp-values.yaml`, only with `SMTP=1`) |
| Alertmanager SMTP password | `mail-pass` (key `gmail-pass`) | you, from `prometheus-grafana/app/alert/email-secrets.example.yml` | Alertmanager config (`app/alert/alertmangerconfig.yml`) |

S3 snapshots and Grafana e-mail are optional: `make logging` and `make monitoring` work without them. The Secret lives in a namespace, so the namespace must exist first (`make monitoring` and `make logging` create it, or run `kubectl create namespace monitoring`).

Example, from a shell, without writing the value to a file:

```sh
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
kubectl -n monitoring create secret generic grafana-smtp \
  --from-literal=GF_SMTP_USER='you@example.com' \
  --from-literal=GF_SMTP_PASSWORD='<app password>'
```

Values that older commits of this repository contained were removed from the current files; treat any credential that was ever committed as exposed and rotate it.
