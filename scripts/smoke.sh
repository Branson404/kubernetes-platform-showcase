#!/usr/bin/env bash
# Check the blue-green release: both colours available, live and preview point at opposite colours
# (the live one as expected), and both Services have endpoints.   scripts/smoke.sh [expected-live-colour]
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=scripts/lib.sh
. scripts/lib.sh
need kubectl

expected="${1:-}"
live="$(k -n "$NAMESPACE" get svc "$RELEASE" -o jsonpath='{.spec.selector.color}')"
preview="$(k -n "$NAMESPACE" get svc "$RELEASE-preview" -o jsonpath='{.spec.selector.color}')"
echo "live=$live preview=$preview"

if [ -n "$expected" ] && [ "$live" != "$expected" ]; then
  echo "FAIL: expected live colour $expected" >&2
  exit 1
fi
if [ "$live" = "$preview" ]; then
  echo "FAIL: live and preview point at the same colour" >&2
  exit 1
fi

for colour in blue green; do
  k -n "$NAMESPACE" rollout status "deploy/$RELEASE-$colour" --timeout=60s
done

for svc in "$RELEASE" "$RELEASE-preview"; do
  endpoints="$(k -n "$NAMESPACE" get endpoints "$svc" -o jsonpath='{.subsets[*].addresses[*].ip}')"
  if [ -z "$endpoints" ]; then
    echo "FAIL: the Service $svc has no endpoints" >&2
    exit 1
  fi
  echo "OK: $(wc -w <<<"$endpoints") endpoint(s) behind $svc"
done
