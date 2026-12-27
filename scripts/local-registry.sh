#!/usr/bin/env bash
# Map the host's localhost:5001 to the registry container from each kind node.
set -euo pipefail
name=shortener-registry
cluster=${KIND_CLUSTER:-gitops}
nodes=$(kind get nodes --name "$cluster")
[[ -n "$nodes" ]] || { echo "Missing kind cluster: $cluster" >&2; exit 1; }
if ! docker container inspect "$name" >/dev/null 2>&1; then
  docker create --name "$name" --network kind --restart unless-stopped \
    -p 127.0.0.1:5001:5000 -v shortener-images:/var/lib/registry \
    registry:3@sha256:b16f50434f3fc0f545c4b340b166b0d80f229c027859729bff1407396d006586
fi
docker start "$name"
[[ $(docker port "$name" 5000/tcp) == 127.0.0.1:5001 ]]
curl -fsS --retry 10 --retry-connrefused --retry-delay 1 http://127.0.0.1:5001/v2/ >/dev/null
for node in $nodes; do
  docker exec -i "$node" sh -eu <<'NODE'
dir=/etc/containerd/certs.d/localhost:5001
mkdir -p "$dir"
cat > "$dir/hosts.toml" <<'HOSTS'
server = "http://shortener-registry:5000"
[host."http://shortener-registry:5000"]
  capabilities = ["pull", "resolve"]
HOSTS
NODE
done
