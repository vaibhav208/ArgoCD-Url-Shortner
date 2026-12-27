#!/usr/bin/env bash
# Test a committed application snapshot before publishing it to the local registry.
set -euo pipefail
cd "$(dirname "$0")/.."
app=../url-shortener
sha=$(git -C "$app" rev-parse --verify "${1:-HEAD}^{commit}")
tmp=$(mktemp -d)
compose() { docker compose -p "shortener-test-$$" -f "$tmp/compose.yaml" -f "$tmp/test.yaml" "$@"; }
cleanup() {
  if [[ -f $tmp/test.yaml ]]; then compose down -v >/dev/null 2>&1 || true; fi
  rm -rf "$tmp"
}
trap cleanup EXIT
git -C "$app" archive "$sha" | tar -x -C "$tmp"
repo=localhost:5001/shortener
for component in api worker frontend; do
  image="$repo/$component:$sha"
  if curl -fsSI -H 'Accept: application/vnd.oci.image.manifest.v1+json, application/vnd.oci.image.index.v1+json' "http://127.0.0.1:5001/v2/shortener/$component/manifests/$sha" >/dev/null 2>&1; then
    docker pull "$image"
  else
    docker build --provenance=false -t "$image" "$tmp/$component"
  fi
done
cat > "$tmp/test.yaml" <<YAML
services:
  api:
    image: $repo/api:$sha
  migrate:
    image: $repo/api:$sha
  worker:
    image: $repo/worker:$sha
  frontend:
    image: $repo/frontend:$sha
    ports: !override
      - "127.0.0.1::8080"
YAML
compose up -d --no-build --wait --wait-timeout 150
address=$(compose port frontend 8080)
PORT="${address##*:}" python3 "$tmp/scripts/test-compose.py"
for component in api worker frontend; do
  docker push "$repo/$component:$sha"
done
echo "Published $sha to $repo"
