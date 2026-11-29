#!/usr/bin/env bash
# Create the local kind cluster if it does not exist yet.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
need kind kubectl

clusters="$(kind get clusters)"
if grep -qx "$CLUSTER" <<<"$clusters"; then
  echo "cluster '$CLUSTER' already exists"
else
  kind create cluster --name "$CLUSTER" --config cluster/kind-config.yaml
fi
k cluster-info
