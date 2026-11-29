#!/usr/bin/env bash
# Switch live traffic to one colour: blue-green with two Deployments and a Service selector.
#   scripts/switch.sh green     # send traffic to the green Deployment
#   scripts/switch.sh blue      # roll back
# The target colour must be fully available first, otherwise nothing is switched.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
need helm kubectl

target="${1:-}"
case "$target" in
  blue | green) ;;
  *)
    echo "usage: $0 blue|green" >&2
    exit 2
    ;;
esac

current="$(k -n "$NAMESPACE" get svc "$RELEASE" -o jsonpath='{.spec.selector.color}')"
if [ "$current" = "$target" ]; then
  echo "already serving $target, nothing to do"
  exit 0
fi

echo "checking that the $target Deployment is available before the switch"
k -n "$NAMESPACE" rollout status "deploy/$RELEASE-$target" --timeout=120s

echo "switching $current -> $target"
h upgrade "$RELEASE" charts/bluegreen-demo -n "$NAMESPACE" --reuse-values --set "activeColor=$target" --wait

now="$(k -n "$NAMESPACE" get svc "$RELEASE" -o jsonpath='{.spec.selector.color}')"
echo "live colour is now: $now (roll back with: $0 $current)"
echo "note: a running 'kubectl port-forward' stays on the old pod. Stop it and run 'make open' again to see the new colour."
