#!/usr/bin/env bash
# One explicit local promotion at a time.
set -euo pipefail
cd "$(dirname "$0")/.."
env=${1:-dev}
[[ $(git branch --show-current) == main ]] || { echo "Use the config main branch"; exit 1; }
file="overlays/$env/kustomization.yaml"
case "$env" in dev|staging|prod) ;; *) echo "Choose dev, staging or prod"; exit 1 ;; esac
[[ -z $(git status --porcelain -- "$file") ]] || { echo "Commit your overlay edits first"; exit 1; }
bash scripts/local-registry.sh
bash scripts/local.sh
export GIT_SOURCE=local
source scripts/source.sh
for i in {1..60}; do
  source_url=$(kubectl --context kind-gitops -n argocd get app "shortener-$env" -o jsonpath='{.spec.source.repoURL}')
  [[ "$source_url" == "$repo" ]] && break
  sleep 2
done
[[ "$source_url" == "$repo" ]] || { echo "Argo CD is not tracking local Git"; exit 1; }
if [[ $env == dev ]]; then
  sha=$(git -C ../url-shortener rev-parse HEAD)
  bash scripts/publish-local.sh "$sha"
  bash scripts/registry.sh "$sha"
else
  from=dev
  if [[ $env == prod ]]; then from=staging; fi
  bash scripts/check.sh "$from"
  python3 scripts/promote.py "$env"
fi
kubectl kustomize "overlays/$env" | kubectl --context kind-gitops apply --dry-run=server -f - >/dev/null
if ! git diff --quiet -- "$file"; then
  git commit --only -m "Deploy local images to $env" -- "$file"
fi
bash scripts/check.sh "$env"
python3 scripts/verify-local.py "$env"
