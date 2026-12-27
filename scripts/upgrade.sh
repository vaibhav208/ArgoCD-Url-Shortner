#!/usr/bin/env bash
# Version change on the recovery cluster only. Restore the previous Helm revision.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/rebuild-env.sh
export HELM_KUBECONTEXT=kind-rebuild
revision=$(helm status traefik -n traefik -o json | python3 -c 'import sys,json;print(json.load(sys.stdin)["version"])')
rollback() {
  helm rollback traefik "$revision" -n traefik --wait
}
bash scripts/routes.sh
helm upgrade traefik traefik --repo https://traefik.github.io/charts --version 37.2.0 -n traefik -f platform/traffic/values.yaml --atomic --wait
trap 'rollback; rm -f "$KUBECONFIG"' EXIT
bash scripts/routes.sh
rollback
trap 'rm -f "$KUBECONFIG"' EXIT
bash scripts/routes.sh
helm history traefik -n traefik --max 3
