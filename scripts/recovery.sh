#!/usr/bin/env bash
# Standalone recovery drill. Keeps the existing kubeconfig and cluster untouched.
set -euo pipefail
cd "$(dirname "$0")/.."
test -s ../.lab-backup/keys.enc
export KUBECONFIG="$(mktemp)"
trap 'rm -f "$KUBECONFIG"' EXIT
if kind get clusters | grep -qx shortener-dr; then
  kind get kubeconfig --name shortener-dr > "$KUBECONFIG"
else
  kind create cluster --name shortener-dr --wait 120s
fi
k() { kubectl --context kind-shortener-dr "$@"; }
k get nodes
kind load docker-image --name shortener-dr shortener/api:dev-v1 shortener/frontend:dev-v1 shortener/worker:dev-v1
k apply -f platform/security
k apply -k platform/metrics
if ! k -n kube-system get deploy sealed-secrets-controller >/dev/null 2>&1; then
  swift scripts/vault.swift decrypt < ../.lab-backup/keys.enc | k create -f -
  k apply -f https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.30.0/controller.yaml
fi
k -n kube-system rollout status deploy/sealed-secrets-controller --timeout=180s
k create ns argocd --dry-run=client -o yaml | k apply -f -
k apply -n argocd --server-side -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.7/manifests/install.yaml
k -n argocd rollout status sts/argocd-application-controller --timeout=240s
ip=$(docker inspect -f '{{.NetworkSettings.Networks.kind.IPAddress}}' shortener-config-git)
[[ "$ip" =~ ^[0-9.]+$ ]]
helm template fleet --set repo="git://$ip/config.git" --show-only templates/dev.yaml |
  sed 's/project: shortener/project: default/;s/shortener-dev/shortener-staging/;s@overlays/dev@overlays/staging@;s/namespace: dev/namespace: staging/' |
  k apply -f -
k -n argocd wait --for=jsonpath='{.status.sync.status}'=Synced app/shortener-staging --timeout=300s
CONTEXT=kind-shortener-dr bash scripts/check.sh staging
