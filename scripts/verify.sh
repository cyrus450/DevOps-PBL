#!/usr/bin/env bash
set -euo pipefail
expected=${1:?Pass v1 or v2}
revision=$(git rev-parse HEAD)
k=(kubectl --context kind-release-demo)
for ((i=0; i<150; i++)); do
  state=$("${k[@]}" -n argocd get application release-demo \
    -o 'jsonpath={.status.sync.revision} {.status.sync.status} {.status.health.status}')
  if [[ "$state" == "$revision Synced Healthy" ]]; then
    "${k[@]}" -n demo rollout status deployment/release-demo --timeout=90s
    served=$(curl -fsS --max-time 5 http://127.0.0.1:8080/version)
    if [[ "$served" == "$expected" ]]; then
      echo "Verified $served at Git revision $revision"
      exit 0
    fi
  fi
  sleep 3
done
echo "Expected $expected at $revision. Last Argo CD state: $state" >&2
"${k[@]}" -n argocd get application release-demo -o yaml
"${k[@]}" -n demo get pods -o wide
exit 1
