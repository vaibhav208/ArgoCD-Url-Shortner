#!/usr/bin/env bash
# Dedicated local lab only. Patches the lab URL and RBAC policy.
set -euo pipefail
cd "$(dirname "$0")/.."
k() { kubectl --context kind-gitops -n argocd "$@"; }
umask 077
file=../.lab-backup/student.enc
if [[ ! -s "$file" ]]; then
  openssl rand -hex 24 | swift scripts/vault.swift encrypt > "$file.tmp"
  mv "$file.tmp" "$file"
fi
swift scripts/vault.swift decrypt < "$file" | htpasswd -niBC 10 student |
  python3 -c 'import json,sys
h=sys.stdin.readline().strip().split(":",1)[1]
assert h.startswith("$2")
print(json.dumps({"stringData":{"dex.student.hash":h}}))' |
  k patch secret argocd-secret --type merge --patch-file /dev/stdin
k patch cm argocd-rbac-cm --patch-file platform/identity/rbac.patch
k patch cm argocd-cm --patch-file platform/identity/dex.patch
k rollout restart deployment/argocd-dex-server
k rollout status deployment/argocd-dex-server --timeout=120s
# Load the bundled Dex provider after its configuration and signing keys are ready.
k rollout restart deployment/argocd-server
k rollout status deployment/argocd-server --timeout=180s
