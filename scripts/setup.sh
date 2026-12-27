#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export CONTEXT=kind-gitops KIND_CLUSTER=gitops GIT_SOURCE=local
k() { kubectl --context "$CONTEXT" "$@"; }
fail() { echo "$*" >&2; exit 1; }
trap 'echo "Setup failed at line $LINENO. Fix the error above and rerun bash scripts/setup.sh." >&2' ERR

echo "[1/5] Checking repositories and tools"
for tool in docker git curl python3 openssl tar; do
  command -v "$tool" >/dev/null || fail "Install $tool first."
done
[[ $(git branch --show-current) == main && -z $(git status --porcelain) ]] ||
  fail "Commit or stash config changes and switch to main first."
git var GIT_AUTHOR_IDENT >/dev/null || fail "Set your Git name and email for the local credentials commit."
if [[ ! -e ../url-shortener ]]; then
  git clone https://github.com/vaibhav208/url-shortener.git ../url-shortener
fi
for sha in $(awk '/newTag:/ {gsub(/"/,"",$2); print $2}' overlays/*/kustomization.yaml | sort -u); do
  git -C ../url-shortener cat-file -e "$sha^{commit}" ||
    git -C ../url-shortener fetch origin "$sha"
done
docker info >/dev/null 2>&1 || docker desktop start --timeout 120 || fail "Start Docker first."
docker compose version
if docker inspect shortener-config-git >/dev/null 2>&1; then
  mount=$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/repos/config.git"}}{{.Source}}{{end}}{{end}}' shortener-config-git)
  [[ ${mount#/host_mnt} == "$(pwd -P)/.git" ]] || fail "Local Git already serves another checkout at $mount."
fi
source scripts/setup-tools.sh

echo "[2/5] Preparing kind and Argo CD"
clusters=$(kind get clusters)
if grep -qx gitops <<< "$clusters"; then
  for node in $(kind get nodes --name gitops); do docker start "$node"; done
  kind export kubeconfig --name gitops
else
  kind create cluster --name gitops --config cluster/kind-config.yaml --wait 180s
fi
for attempt in {1..60}; do
  if k get nodes >/dev/null 2>&1; then break; fi
  sleep 2
done
k wait --for=condition=Ready nodes --all --timeout=240s
k create namespace argocd --dry-run=client -o yaml | k apply -f -
if ! k -n argocd get deployment argocd-server >/dev/null 2>&1; then
  k -n argocd apply --server-side -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.7/manifests/install.yaml
fi
k -n argocd rollout status deploy/argocd-server --timeout=360s

echo "[3/5] Preparing credentials, building and testing images, and deploying from local Git"
bash scripts/bootstrap.sh --local-setup
echo "[4/5] Configuring monitoring and rollout tools"
bash scripts/operations.sh
bash scripts/extensions.sh
echo "[5/5] Checking deployments, redirects, workers, network policies and image digests"
for ns in dev staging prod; do
  k -n argocd wait --for=create app/shortener-"$ns" --timeout=240s
  k -n "$ns" wait --for=create deployment/frontend --timeout=360s
done
bash scripts/check-all.sh
python3 scripts/verify-local.py
echo "Ready. Open http://gateway.localhost:8880/"
echo "For Argo CD run kubectl --context kind-gitops -n argocd port-forward svc/argocd-server 8090:443"
