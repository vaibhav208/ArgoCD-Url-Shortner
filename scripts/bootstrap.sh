#!/usr/bin/env bash
# Existing kind-gitops with Argo CD installed. Restore the key before installing the controller.
set -euo pipefail
cd "$(dirname "$0")/.."
k() { kubectl --context "${CONTEXT:-kind-gitops}" "$@"; }
k get namespace argocd
if ! k -n kube-system get deployment sealed-secrets-controller >/dev/null 2>&1; then
  if [[ ${1:-} != --local-setup ]]; then
    test -s ../.lab-backup/keys.enc || { echo "Missing local Sealed Secrets recovery key" >&2; exit 1; }
    swift scripts/vault.swift decrypt < ../.lab-backup/keys.enc | k create -f -
  fi
  k apply -f https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.30.0/controller.yaml
fi
k -n kube-system rollout status deployment/sealed-secrets-controller --timeout=360s
if [[ ${1:-} == --local-setup ]]; then
  python3 scripts/init-secrets.py
fi
k apply -k platform/metrics
k apply -f platform/security
k create namespace lab-logs --dry-run=client -o yaml | k apply -f -
k -n lab-logs apply -f platform/logs
bash scripts/traffic.sh
# Keep the original dev-v1 images for the standalone operations drills.
bash scripts/images.sh
bash scripts/local-registry.sh
for sha in $(awk '/newTag:/ {gsub(/"/,"",$2); print $2}' overlays/*/kustomization.yaml | sort -u); do
  bash scripts/publish-local.sh "$sha"
done
if [[ ${GIT_SOURCE:-local} == local ]]; then
  bash scripts/local.sh
else
  source scripts/source.sh
  k apply -f bootstrap/root.yaml
fi
