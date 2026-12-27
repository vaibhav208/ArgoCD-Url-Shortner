#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../../url-shortener"
images=()
for component in api worker frontend; do
  image="shortener/$component:${1:-dev-v1}"
  docker build --provenance=false -t "$image" "$component"
  images+=("$image")
done
kind load docker-image --name "${KIND_CLUSTER:-gitops}" "${images[@]}"
