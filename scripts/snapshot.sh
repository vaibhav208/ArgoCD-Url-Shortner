#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
dest=$(mktemp -d ../.lab-backup/snapshot.XXXXXX)
for ns in dev staging prod; do
  kubectl --context kind-gitops -n "$ns" exec db-0 -- pg_dump -U app -d shortener -Fc |
    swift scripts/vault.swift encrypt > "$dest/$ns.enc"
  swift scripts/vault.swift decrypt < "$dest/$ns.enc" |
    kubectl --context kind-gitops -n "$ns" exec -i db-0 -- pg_restore -l | grep 'TABLE DATA public links'
  kubectl --context kind-gitops -n "$ns" exec db-0 -- psql -U app -d shortener -Atc 'select count(*) from links' > "$dest/$ns.count"
done
echo "$dest"
