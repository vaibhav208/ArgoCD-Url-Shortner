#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export HELM_KUBECONTEXT="${CONTEXT:-kind-gitops}"
kubectl --context "${CONTEXT:-kind-gitops}" apply --server-side -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.3.0/standard-install.yaml
helm upgrade --install traefik traefik --repo https://traefik.github.io/charts --version 37.1.1 -n traefik --create-namespace -f platform/traffic/values.yaml --wait
helm upgrade --install cert-manager cert-manager --repo https://charts.jetstack.io --version v1.18.2 -n cert-manager --create-namespace --set crds.enabled=true --wait
