#!/usr/bin/env bash
# Shared helpers for the scripts in this directory. Source it, do not run it.

need() {
  for tool in "$@"; do
    command -v "$tool" >/dev/null 2>&1 || {
      echo "missing tool: $tool" >&2
      exit 127
    }
  done
}

# One cluster name drives everything: the kind cluster, the kubectl context and the helm context.
CLUSTER="${CLUSTER:-platform}"
# shellcheck disable=SC2034  # used by the scripts that source this file
RELEASE="${RELEASE:-bluegreen-demo}"
# shellcheck disable=SC2034  # used by the scripts that source this file
NAMESPACE="${NAMESPACE:-demo}"
CONTEXT="kind-$CLUSTER"

# kubectl and helm pinned to the demo cluster, whatever the current context is.
k() { kubectl --context "$CONTEXT" "$@"; }
h() { helm --kube-context "$CONTEXT" "$@"; }
