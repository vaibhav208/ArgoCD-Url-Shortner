#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
k() { kubectl --context "${CONTEXT:-kind-gitops}" -n release-lab "$@"; }
k create ns release-lab --dry-run=client -o yaml | k apply -f -
k apply --dry-run=server -f experiments/releases
k apply -f experiments/releases
# Allow repeated drills to reset the active color.
k patch rollout colors --type=merge -p '{"spec":{"strategy":{"blueGreen":{"autoPromotionEnabled":true}}}}'
phase() {
  k wait --for=jsonpath='{.status.phase}'="$2" rollout/"$1" --timeout=180s
}
phase colors Healthy
phase canary Healthy
k patch rollout colors --type=merge -p '{"spec":{"strategy":{"blueGreen":{"autoPromotionEnabled":false}}}}'
k patch rollout colors --type=merge -p '{"spec":{"template":{"metadata":{"labels":{"color":"green","run":"'"$(date +%s)"'"}}}}}'
phase colors Paused
hash() { k get svc "$1" -o jsonpath='{.spec.selector.rollouts-pod-template-hash}'; }
preview=$(hash preview)
[[ -n "$preview" && $(hash active) != "$preview" ]]
k patch rollout colors --type=merge -p '{"spec":{"strategy":{"blueGreen":{"autoPromotionEnabled":true}}}}'
phase colors Healthy
[[ $(hash active) == "$preview" ]]
echo "Blue-green switched to preview"
k patch rollout canary --type=json -p='[
  {"op":"replace","path":"/spec/template/metadata/labels/version","value":"candidate"},
  {"op":"replace","path":"/spec/template/spec/containers/0/env/0/value","value":"500"}
]'
phase canary Degraded
k get analysisrun
k get analysisrun --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1].status.metricResults[0].measurements[-1].value}' | grep -Fx '[1]'
k apply -f experiments/releases/canary.yaml
phase canary Healthy
