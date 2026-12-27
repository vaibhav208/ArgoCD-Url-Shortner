#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
k() { kubectl --context "${CONTEXT:-kind-gitops}" "$@"; }
k create namespace release-lab --dry-run=client -o yaml | k apply -f -
k apply -f platform/argocd/plugin.yaml -f platform/argocd/receiver.yaml
k -n argocd patch configmap argocd-cm --patch-file platform/argocd/health.patch
k -n argocd patch configmap argocd-notifications-cm --patch-file platform/argocd/notifications.patch
k -n argocd patch deploy argocd-repo-server --patch-file platform/argocd/repo.patch
k -n argocd rollout status deploy/argocd-repo-server --timeout=120s
k -n release-lab rollout status deploy/receiver --timeout=120s
ip=$(docker inspect -f '{{.NetworkSettings.Networks.kind.IPAddress}}' shortener-config-git)
[[ "$ip" =~ ^[0-9.]+$ ]]
sed "s|repoURL: .*|repoURL: git://$ip/config.git|" bootstrap/revision.yaml | k apply -f -
k -n argocd wait --for=jsonpath='{.status.sync.status}'=Synced app/revision-demo --timeout=90s
k -n release-lab get cm build-info -o jsonpath='{.data.revision}'
