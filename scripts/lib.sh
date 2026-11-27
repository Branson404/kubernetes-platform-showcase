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

# shellcheck disable=SC2034  # used by the scripts that source this file
CLUSTER="${CLUSTER:-platform}"
RELEASE="${RELEASE:-bluegreen-demo}"
NAMESPACE="${NAMESPACE:-demo}"
