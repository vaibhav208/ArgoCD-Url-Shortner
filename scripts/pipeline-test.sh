#!/usr/bin/env bash
# Exercise the branch and review flow entirely in disposable local repositories.
set -euo pipefail
cd "$(dirname "$0")/.."
sha=0123456789abcdef0123456789abcdef01234567
lab=$(mktemp -d)
trap 'rm -rf "$lab"' EXIT
git clone -q --bare --no-local . "$lab/config.git"
git clone -q "$lab/config.git" "$lab/reviewer"
cd "$lab/reviewer"
git config user.name lab
git config user.email lab@example.invalid
bash scripts/registry.sh "$sha"
git commit -qam 'Update dev'
git push -q origin main
for env in staging prod; do
  git switch -qc "promote/$env"
  python3 scripts/promote.py "$env"
  git commit -qam "Propose $env"
  [[ $(git diff --name-only main) == "overlays/$env/kustomization.yaml" ]]
  git push -q origin HEAD
  git switch -q main
  git merge -q --no-ff "promote/$env" -m "Local review $env"
  git push -q origin main
done
for env in dev staging prod; do
  rendered=$(kubectl kustomize "overlays/$env")
  [[ $(grep -c "image: localhost:5001/shortener/.*:$sha" <<< "$rendered") == 6 ]]
  echo "$env verified $sha"
done
