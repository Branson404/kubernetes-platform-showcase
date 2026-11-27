#!/usr/bin/env bash
# Create the local kind cluster if it does not exist yet.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
need kind kubectl

if kind get clusters | grep -qx "$CLUSTER"; then
  echo "cluster '$CLUSTER' already exists"
else
  kind create cluster --config cluster/kind-config.yaml
fi
kubectl cluster-info --context "kind-$CLUSTER"
