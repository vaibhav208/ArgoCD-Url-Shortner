#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
kubectl --context "${CONTEXT:-kind-gitops}" -n argocd annotate app shortener-root argocd.argoproj.io/refresh=hard --overwrite
for env in dev staging prod; do
  bash scripts/check.sh "$env"
  bash scripts/egress.sh "$env"
done
bash scripts/routes.sh
kubectl --context "${CONTEXT:-kind-gitops}" -n argocd get applications
