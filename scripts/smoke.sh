#!/usr/bin/env bash
# Check the blue-green release: both colours available, the live Service targets the expected
# colour, and it has endpoints.   scripts/smoke.sh [expected-colour]
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
need kubectl

expected="${1:-}"
live="$(kubectl -n "$NAMESPACE" get svc "$RELEASE" -o jsonpath='{.spec.selector.color}')"
preview="$(kubectl -n "$NAMESPACE" get svc "$RELEASE-preview" -o jsonpath='{.spec.selector.color}')"
echo "live=$live preview=$preview"

if [ -n "$expected" ] && [ "$live" != "$expected" ]; then
  echo "FAIL: expected live colour $expected" >&2
  exit 1
fi

for colour in blue green; do
  kubectl -n "$NAMESPACE" rollout status "deploy/$RELEASE-$colour" --timeout=60s
done

endpoints="$(kubectl -n "$NAMESPACE" get endpoints "$RELEASE" -o jsonpath='{.subsets[*].addresses[*].ip}')"
if [ -z "$endpoints" ]; then
  echo "FAIL: the live Service has no endpoints" >&2
  exit 1
fi
echo "OK: $(echo "$endpoints" | wc -w) endpoint(s) behind the live Service"
