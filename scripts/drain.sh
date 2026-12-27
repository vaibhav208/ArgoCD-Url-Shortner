#!/usr/bin/env bash
# Exercise real eviction on the disposable cluster only, before restoring databases.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/rebuild-env.sh
k() { kubectl --context kind-rebuild "$@"; }
node=rebuild-worker
k -n argocd rollout status statefulset/argocd-redis-ha-server --timeout=300s
# A local PVC stays on its node. Verify the fresh lab is empty before eviction.
for ns in dev staging prod; do
  count=$(k -n "$ns" exec db-0 -- psql -U app -d shortener -Atc 'select count(*) from links')
  [[ "$count" == 0 ]] || { echo "Perform this drill before importing data"; exit 1; }
done
trap 'k uncordon "$node"; rm -f "$KUBECONFIG"' EXIT
k drain "$node" --ignore-daemonsets --delete-emptydir-data --timeout=150s
k -n argocd get deployment argocd-server -o json | python3 -c '
import json,sys
assert json.load(sys.stdin)["status"].get("availableReplicas",0) >= 1'
k uncordon "$node"
trap 'rm -f "$KUBECONFIG"' EXIT
for name in deployment/argocd-server deployment/argocd-repo-server statefulset/argocd-redis-ha-server; do
  k -n argocd rollout status "$name" --timeout=300s
done
