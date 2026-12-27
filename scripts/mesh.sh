#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/rebuild-env.sh
export HELM_KUBECONTEXT=kind-rebuild
charts=${1:?Pass absolute path to Istio 1.28.3 manifests/charts}
helm upgrade --install istio-base "$charts/base" -n istio-system --create-namespace --wait
helm upgrade --install istiod "$charts/istio-control/istio-discovery" -n istio-system --set pilot.autoscaleEnabled=false --set pilot.resources.requests.memory=256Mi --set pilot.resources.requests.cpu=100m --wait
k() { kubectl --context kind-rebuild -n mesh-lab "$@"; }
k create namespace mesh-lab --dry-run=client -o yaml | k apply -f -
k label ns mesh-lab istio-injection=enabled --overwrite
k apply --dry-run=server -f experiments/mesh
k apply -f experiments/mesh
k wait --for=condition=Ready pod/client pod/plaintext --timeout=240s
k rollout status deployment/echo --timeout=240s
k get pods
k exec client -c probe -- python -c 'import httpx; print(httpx.get("http://echo:8000").raise_for_status().status_code)'
k exec plaintext -c probe -- python -c '
import httpx
try: httpx.get("http://echo:8000")
except (httpx.ReadError,httpx.RemoteProtocolError):
    print("Plaintext rejected")
else: raise RuntimeError("Expected mTLS rejection")'
