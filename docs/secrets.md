# Secrets

No credential is stored in this repository. Anything secret is created in the cluster by hand (or by your own secret manager) before the chart that needs it is installed.

| What | Secret | Created by | Used by |
| --- | --- | --- | --- |
| Elasticsearch `elastic` password | `elasticsearch-master-credentials` (key `password`) | the Elasticsearch chart itself | Filebeat (`elk/filebeat-values.yaml`) |
| S3 snapshot keys (optional) | `elasticsearch-s3-credentials` | you, from `elk/elasticsearch-s3-credentials.example.yaml` | Elasticsearch keystore (`elk/es-values.yaml`) |
| Grafana SMTP login | `grafana-smtp` (keys `GF_SMTP_USER`, `GF_SMTP_PASSWORD`) | you | Grafana (`prometheus-grafana/custom-kube-prometheus-stack.yaml`) |
| Alertmanager SMTP password | `mail-pass` (key `gmail-pass`) | you, from `prometheus-grafana/app/alert/email-secrets.example.yml` | Alertmanager config (`app/alert/alertmangerconfig.yml`) |

Example, from a shell, without writing the value to a file:

```sh
kubectl -n monitoring create secret generic grafana-smtp \
  --from-literal=GF_SMTP_USER='you@example.com' \
  --from-literal=GF_SMTP_PASSWORD='<app password>'
```

Values that older commits of this repository contained were removed from the current files; treat any credential that was ever committed as exposed and rotate it.
