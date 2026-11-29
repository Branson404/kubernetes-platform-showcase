# Blue-green deployment

Two ways to do blue-green are kept here, on purpose.

## 1. Plain Kubernetes: two Deployments and a Service selector (`charts/bluegreen-demo`)

```mermaid
flowchart LR
  user([Users]) --> live[Service bluegreen-demo<br/>selector color=blue]
  tester([Tester]) --> prev[Service bluegreen-demo-preview<br/>selector color=green]
  live --> blue[Deployment bluegreen-demo-blue]
  prev --> green[Deployment bluegreen-demo-green]
```

- Both colours always run. The live Service selects `color: <activeColor>`, the preview Service selects the other colour.
- To release a new version: set the idle colour's tag in `versions`, deploy, look at it through the preview Service, then switch.
- The switch updates the selectors of both Services (live gets the new colour, preview the other one) and the `bluegreen-demo/active-color` annotation on the live Service. Endpoint updates take a moment to propagate, then it is instant and so is the rollback. No pod restarts.
- `kubectl port-forward` binds to one pod when it starts and keeps it after the switch. Stop it and run `make open` again to see the new colour.

```sh
make up deploy              # cluster, then the release (blue is live)
make open                   # live on :8080, preview on :8081
make switch COLOR=green     # waits for green to be available, then moves traffic
make switch COLOR=blue      # rollback
make smoke                  # both Deployments ready, live and preview on opposite colours, both Services have endpoints
```

`make deploy` runs `helm upgrade --reuse-values`, so a colour switch or a version you set earlier with `--set` is kept when you deploy again.

What it does not do: it does not check the new version's quality, it does not migrate data, and a new version must be compatible with whatever the old one writes. Keeping both colours running doubles the pod cost.

## 2. Argo Rollouts (`bluegreen/argo-rollouts`)

The original manifests of this repository: a `Rollout` with `strategy.blueGreen`, an active and a preview Service, and ingress variants. `autoPromotionEnabled: false` means a person promotes the new revision (`kubectl argo rollouts promote bluegreen-demo`). It needs the Argo Rollouts controller installed in the cluster, which this repository does not install for you.

Use the Helm chart when you want to see the mechanism with nothing but Kubernetes. Use Argo Rollouts when you want promotion, analysis and automatic scale-down of the old revision.
