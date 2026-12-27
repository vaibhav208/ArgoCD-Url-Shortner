#!/usr/bin/env bash
# Temporary loopback proxy, limited to the Kubernetes version endpoint.
set -euo pipefail
log=$(mktemp)
kubectl --context kind-gitops proxy --address=127.0.0.1 --port=0 --accept-paths='^/version$' > "$log" 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; rm -f "$log"' EXIT
for i in {1..40}; do
  url=$(sed -n 's/.*127.0.0.1:\([0-9]*\).*/http:\/\/127.0.0.1:\1/p' "$log" | head -1)
  if [[ -n $url ]]; then break; fi
  sleep 0.25
done
kill -0 "$pid"
curl -fsS "$url/version" | python3 -c 'import sys,json;print(json.load(sys.stdin)["gitVersion"])'
[[ $(curl -s -o /dev/null -w '%{http_code}' "$url/api") == 403 ]]
echo "Other API paths denied"
