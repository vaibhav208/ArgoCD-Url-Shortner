#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG="$(mktemp)"
trap 'rm -f "$KUBECONFIG"' EXIT
kind create cluster --name rebuild --config cluster/rebuild.yaml --wait 120s
# Redis HA requires three schedulable nodes in this lab.
kubectl --context kind-rebuild taint nodes rebuild-control-plane node-role.kubernetes.io/control-plane:NoSchedule-
kubectl --context kind-rebuild create namespace argocd
kubectl --context kind-rebuild apply -n argocd --server-side -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.7/manifests/ha/install.yaml
export CONTEXT=kind-rebuild KIND_CLUSTER=rebuild
bash scripts/bootstrap.sh
bash scripts/operations.sh
bash scripts/extensions.sh
