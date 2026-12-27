#!/usr/bin/env bash
set -euo pipefail
cert=$(mktemp)
trap 'rm -f "$cert"' EXIT
kubectl --context "${CONTEXT:-kind-gitops}" -n dev wait --for=condition=Ready certificate/shortener --timeout=90s
kubectl --context "${CONTEXT:-kind-gitops}" -n dev get secret shortener-tls -o jsonpath='{.data.tls\.crt}' | openssl base64 -d -A > "$cert"
curl -fsS --resolve short.localhost:${HTTPS_PORT:-8443}:127.0.0.1 --cacert "$cert" https://short.localhost:${HTTPS_PORT:-8443}/ | grep '<title>'
curl -fsS -H 'Host: gateway.localhost' http://127.0.0.1:${HTTP_PORT:-8880}/ | grep '<title>'
