#!/usr/bin/env bash
# Delete the local kind cluster. Everything in it is lost.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
need kind

kind delete cluster --name "$CLUSTER"
