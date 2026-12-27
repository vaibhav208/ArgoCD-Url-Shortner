#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
git rev-parse --verify main
# Only expose this repo to the Docker network. No host port.
if ! docker inspect shortener-config-git >/dev/null 2>&1; then
  docker build -f scripts/Git.Dockerfile -t shortener-git:local scripts
  docker create --name shortener-config-git --network kind \
    -v "$PWD/.git:/repos/config.git:ro" shortener-git:local \
    -c safe.directory=/repos/config.git daemon --export-all --base-path=/repos /repos/config.git
fi
docker start shortener-config-git
ip=$(docker inspect -f '{{.NetworkSettings.Networks.kind.IPAddress}}' shortener-config-git)
[[ "$ip" =~ ^[0-9.]+$ ]]
sed "s|https://github.com/vaibhav208/ArgoCD-Url-Shortner.git|git://$ip/config.git|g" bootstrap/root.yaml |
  kubectl --context "${CONTEXT:-kind-gitops}" apply -f -
# Reconnect the optional revision lab after the server gets a new Docker IP.
if kubectl --context "${CONTEXT:-kind-gitops}" -n argocd get app revision-demo >/dev/null 2>&1; then
  sed "s|repoURL: .*|repoURL: git://$ip/config.git|" bootstrap/revision.yaml |
    kubectl --context "${CONTEXT:-kind-gitops}" apply -f -
fi
