#!/usr/bin/env bash
set -euo pipefail
kubectl --context "${CONTEXT:-kind-gitops}" -n "${1:-dev}" exec -i deploy/api -- python - <<'PY'
import httpx
from title import fetch_title
assert fetch_title("https://example.com/") == "Example Domain"
assert httpx.get("http://db:5432").status_code == 403
assert httpx.get("http://example.org").status_code == 403
try:
    httpx.get("https://example.com/", trust_env=False, timeout=3)
except (httpx.ConnectTimeout, httpx.ConnectError):
    print("Approved proxy request passed, disallowed and direct requests blocked")
else:
    raise RuntimeError("Direct access still works. Check NetworkPolicy enforcement.")
PY
