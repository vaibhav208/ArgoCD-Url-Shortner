#!/usr/bin/env bash
# A separate namespace holds only disposable test resources.
set -euo pipefail
cd "$(dirname "$0")/.."
k() { kubectl --context kind-gitops "$@"; }
ns="drill-$(date +%s)"
ip=$(docker inspect -f '{{.NetworkSettings.Networks.kind.IPAddress}}' shortener-config-git)
[[ "$ip" =~ ^[0-9.]+$ ]]
k create ns "$ns"
sed -e "s|repoURL: .*|repoURL: git://$ip/config.git|" -e "s/revision-demo/$ns/" \
    -e "s/namespace: release-lab/namespace: $ns/" -e '/  annotations:/d' \
    -e 's@    notifications.*@  finalizers: [resources-finalizer.argocd.argoproj.io]@' bootstrap/revision.yaml |
    k apply -f -
k -n "$ns" wait --for=create cm/build-info --timeout=90s
k -n "$ns" run broken --image=shortener/api:dev-v1 --image-pull-policy=Never --restart=Never --command -- python -c 'raise RuntimeError("intentional startup failure")'
k -n "$ns" wait --for=jsonpath='{.status.phase}'=Failed pod/broken --timeout=60s
k -n "$ns" logs broken | grep 'intentional startup failure'
k -n "$ns" run tag --image=shortener/api:missing --image-pull-policy=Never --command -- python -m http.server 8000
k -n "$ns" wait --for=jsonpath='{.status.containerStatuses[0].state.waiting.reason}'=ErrImageNeverPull pod/tag --timeout=60s
k -n "$ns" set image pod/tag tag=shortener/api:dev-v1
# The fixed image runs an isolated test server.
k -n "$ns" wait --for=condition=Ready pod/tag --timeout=60s
k -n argocd delete application "$ns" --timeout=90s
k -n "$ns" wait --for=delete cm/build-info --timeout=45s
k delete namespace "$ns" --timeout=120s
