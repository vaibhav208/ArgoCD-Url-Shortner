#!/usr/bin/env bash
set -euo pipefail
export HELM_KUBECONTEXT="${CONTEXT:-kind-gitops}"
helm upgrade --install prometheus prometheus --repo https://prometheus-community.github.io/helm-charts --version 27.32.0 --namespace monitoring --create-namespace --set alertmanager.enabled=false --set prometheus-node-exporter.enabled=false --set kube-state-metrics.enabled=false --set prometheus-pushgateway.enabled=false --set server.persistentVolume.enabled=false --set server.retention=6h --wait
helm upgrade --install argo-rollouts argo-rollouts --repo https://argoproj.github.io/argo-helm --version 2.40.5 --namespace argo-rollouts --create-namespace --set controller.replicas=1 --wait
