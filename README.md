# Kubernetes platform showcase

[![ci](https://github.com/Branson404/kubernetes-platform-showcase/actions/workflows/ci.yml/badge.svg)](https://github.com/Branson404/kubernetes-platform-showcase/actions/workflows/ci.yml)

A small local Kubernetes platform that shows four things working together: **blue-green releases**, **metrics and alerting** (Prometheus, Alertmanager, Grafana), **centralised logging** (Elasticsearch, Filebeat, Kibana) and **CI checks** for the manifests. Everything runs on a laptop with `kind`.

```mermaid
flowchart TB
  subgraph cluster[kind cluster: platform]
    subgraph demo[namespace demo]
      live[Service bluegreen-demo<br/>selects color=blue] --> blue[Deployment blue]
      prev[Service bluegreen-demo-preview<br/>selects color=green] --> green[Deployment green]
    end
    subgraph dev[namespace dev]
      a[service-a] --> b[service-b]
    end
    subgraph monitoring[namespace monitoring]
      prom[Prometheus] --> graf[Grafana]
      prom --> alert[Alertmanager]
    end
    subgraph elk[namespace elk]
      fb[Filebeat DaemonSet] --> es[(Elasticsearch)] --> kib[Kibana]
    end
    a -. /metrics .-> prom
    demo -. container logs .-> fb
    dev -. container logs .-> fb
  end
  dev_machine([make up / deploy / switch]) --> cluster
  ci[GitHub Actions: yamllint, shellcheck,<br/>helm lint, kubeconform] -. checks .-> dev_machine
```

## What is in here

| Path | What it is |
| --- | --- |
| `charts/bluegreen-demo` | Helm chart: two Deployments (blue, green), a live Service and a preview Service. Switching colour changes one Service selector. |
| `bluegreen/argo-rollouts` | The same idea with Argo Rollouts (`strategy.blueGreen`). Needs the Argo Rollouts controller. |
| `prometheus-grafana/` | kube-prometheus-stack values, alert rules, an Alertmanager e-mail route, a ServiceMonitor, a Grafana dashboard and two sample Node.js services that expose `/metrics`. |
| `elk/` | Helm values for Elasticsearch, Kibana and Filebeat. |
| `cluster/`, `scripts/`, `Makefile` | The local cluster and the commands that drive it. |
| `.github/workflows/ci.yml` | YAML lint, ShellCheck, `helm lint`, `kubeconform`. |
| `docs/` | How blue-green works here (`blue-green.md`) and where secrets live (`secrets.md`). |

## Try it

You need `docker`, `kind`, `kubectl` and `helm`.

```sh
make up                  # two-node kind cluster
make deploy              # blue-green demo, blue is live
make open                # live app on :8080, preview app on :8081
make switch COLOR=green  # waits for green, then moves traffic; switch back to roll back
make smoke               # both colours ready, live and preview on opposite colours, endpoints present
```

`make open` uses `kubectl port-forward`, which stays on the pod it started with: stop it and run `make open` again after a switch to see the new colour. Everything uses one cluster name (`CLUSTER=platform` by default) for kind, kubectl and helm, so the current kubectl context does not matter; use `make up CLUSTER=demo` for another name.

Metrics and logs are separate steps because they are heavier (the logging stack alone asks for several GB of memory):

```sh
make app                 # build the sample services and load them into kind
make monitoring          # kube-prometheus-stack (add SMTP=1 for Grafana e-mail, needs a Secret, docs/secrets.md)
make dashboards          # Grafana dashboard for the sample app
make alerts              # alert rules, ServiceMonitor, Alertmanager route (after monitoring and app; needs the mail-pass Secret)
make logging             # Elasticsearch, Kibana, Filebeat (add S3=1 for the S3 snapshot repository, needs a Secret)
make down                # delete the cluster
```

`make alerts` is separate on purpose: it needs the Prometheus Operator CRDs from `make monitoring` and the sample services from `make app`, and an Alertmanager e-mail route you configure yourself (`prometheus-grafana/app/alert`). It is the same as `kubectl apply -k prometheus-grafana/app/alert`.

## Design notes

- **Blue-green by selector.** Both colours always run, so the switch and the rollback are one field changing on one Service and take effect at once. The cost is double the pods during a release, and a new version has to work with the data the old one wrote. The chart rejects any colour other than `blue` or `green`. See `docs/blue-green.md`.
- **No credentials in git.** Passwords come from Kubernetes Secrets; the two Secret manifests are `*.example` templates. See `docs/secrets.md`.
- **Alerts.** `prometheus-grafana/app/alert` has a high-CPU and a pod-restart rule and an Alertmanager e-mail route (set your own address and the `mail-pass` Secret).

## Status, stated plainly

This is a demo and learning platform, not a production setup.

| Check | State |
| --- | --- |
| `helm lint` (both colours), `helm template`, an invalid colour is rejected, `kubeconform` on the rendered chart | run (Helm 4.3.2, kubeconform) |
| The Elasticsearch, Kibana, Filebeat and kube-prometheus-stack charts render with the values here and pass `kubeconform` (CRDs skipped); Filebeat renders the password from the Secret | run, charts pinned |
| The three kustomizations (`dashboards`, `app/alert`, `app/kubernetes-manifest`) build | run (kubectl 1.31) |
| ShellCheck on `scripts/*.sh`, yamllint with `.yamllint.yml`, `bash -n`, dashboard JSON | run, no findings |
| `make up`, `deploy`, `switch`, `smoke`, `monitoring`, `logging`, `alerts` against a real kind cluster | **not run yet** |

Known limits: Elasticsearch runs as a single node with TLS verification switched off for Filebeat and Kibana (self-signed certificate), so it is for a lab only. The sample services' `LoadBalancer` Services stay pending on kind, use port-forward. Third-party chart versions are pinned in the `Makefile` (Elastic charts 8.5.1, kube-prometheus-stack 94.2.1); the sample Node.js images are built locally by `make app`.

## Credits

The blue-green demo images are `argoproj/rollouts-demo` from the Argo Project. The two sample Node.js services started from a public Prometheus demo; the Dockerfiles, manifests, alerts and dashboard here were adapted for this repository.
