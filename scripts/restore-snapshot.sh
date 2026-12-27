#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "${2:-rebuild}" in
  rebuild) source scripts/rebuild-env.sh ;;
  gitops) CONTEXT=kind-gitops ;;
  *) echo "Use rebuild or gitops" >&2; exit 1 ;;
esac
dir=${1:?provide snapshot directory relative to config checkout}
for ns in dev staging prod; do
  db() { kubectl --context "$CONTEXT" -n "$ns" exec -i db-0 -- "$@"; }
  count() { db psql -X -U app -d shortener -Atc 'select count(*) from links'; }
  expected=$(cat "$dir/$ns.count")
  [[ $(count) == 0 ]] || { echo "Refusing to overwrite populated $ns"; exit 1; }
  swift scripts/vault.swift decrypt < "$dir/$ns.enc" |
    db pg_restore --exit-on-error --single-transaction --data-only --no-owner -U app -d shortener
  [[ $(count) == "$expected" ]]
  echo "$ns verified $expected restored links"
done
