#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ns=${1:-dev}
k() { kubectl --context "${CONTEXT:-kind-gitops}" "$@"; }
k kustomize overlays/"$ns" | k apply --dry-run=server -f - >/dev/null
app=shortener-$ns
k -n argocd annotate application "$app" argocd.argoproj.io/refresh=hard --overwrite
target="$(git rev-parse main) Synced Healthy"
wait_healthy() {
  for i in {1..90}; do
    status=$(k -n argocd get application "$app" -o jsonpath='{.status.sync.revision} {.status.sync.status} {.status.health.status}')
    [[ $status == "$target" ]] && { echo "$status"; return 0; }
    sleep 2
  done
  echo "$status" >&2
  return 1
}
wait_healthy
k -n "$ns" get pods
log=$(mktemp)
kubectl --context "${CONTEXT:-kind-gitops}" -n "$ns" port-forward --address 127.0.0.1 svc/frontend :8080 > "$log" 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; rm -f "$log"' EXIT
for i in {1..50}; do
  port=$(sed -n 's/^Forwarding from 127.0.0.1:\([0-9]*\) .*/\1/p' "$log")
  if [[ -n $port ]]; then break; fi
  sleep 0.2
done
[[ -n "$port" ]] || { cat "$log"; exit 1; }
PORT="$port" python3 scripts/smoke.py
wait_healthy
k -n argocd get application "$app"
