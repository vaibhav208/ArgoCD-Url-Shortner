#!/usr/bin/env bash
# Migrate existing database credentials without changing the password on a PVC.
set -euo pipefail
cd "$(dirname "$0")/.."
for ns in dev staging prod; do
  for name in postgres connection; do
    source=$(kubectl --context kind-gitops -n "$ns" get sts db -o jsonpath='{.spec.template.spec.containers[0].envFrom[0].secretRef.name}')
    if [[ "$name" == connection ]]; then
      source=$(kubectl --context kind-gitops -n "$ns" get deploy api -o jsonpath='{.spec.template.spec.containers[0].envFrom[0].secretRef.name}')
    fi
    out=overlays/$ns/$name.yaml
    kubectl --context kind-gitops -n "$ns" get secret "$source" -o json |
      python3 -c 'import sys,json
s=json.load(sys.stdin)
json.dump(dict(apiVersion="v1",kind="Secret",metadata=dict(name=sys.argv[1],namespace=sys.argv[2]),data=s["data"]),sys.stdout)' "$name" "$ns" |
      kubeseal --context kind-gitops --format yaml > "$out.tmp"
    kubeseal --context kind-gitops --validate < "$out.tmp"
    mv "$out.tmp" "$out"
  done
done
