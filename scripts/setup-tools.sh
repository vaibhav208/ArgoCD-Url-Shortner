#!/usr/bin/env bash
# Sourced by setup.sh. Keep downloaded binaries out of Git.
os=$(uname -s | tr '[:upper:]' '[:lower:]')
case $(uname -m) in
  arm64|aarch64) arch=arm64 ;;
  x86_64) arch=amd64 ;;
  *) echo "Unsupported CPU" >&2; exit 1 ;;
esac
bin="$PWD/.lab-tools"
mkdir -p "$bin"
export PATH="$bin:$PATH"

install_tool() (
  set -euo pipefail
  name=$1 url=$2 sums=$3 member=${4:-}
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  cd "$tmp"
  file=${url##*/}
  curl -fsSL --connect-timeout 15 --retry 3 "$url" -o "$file"
  curl -fsSL --connect-timeout 15 --retry 3 "$sums" -o sums
  expected=$(awk -v f="$file" 'NF==1 || $2==f || $2=="*"f {print $1}' sums)
  [[ $expected =~ ^[0-9a-f]{64}$ ]] || { echo "Missing checksum for $file" >&2; exit 1; }
  if command -v sha256sum >/dev/null; then
    echo "$expected  $file" | sha256sum -c -
  else
    echo "$expected  $file" | shasum -a 256 -c -
  fi
  if [[ -n $member ]]; then tar -xzf "$file" "$member"; file=$member; fi
  install -m 755 "$file" "$bin/$name"
)
kind_url=https://github.com/kubernetes-sigs/kind/releases/download/v0.33.0/kind-$os-$arch
kubectl_url=https://dl.k8s.io/release/v1.35.0/bin/$os/$arch/kubectl
helm_url=https://get.helm.sh/helm-v3.18.6-$os-$arch.tar.gz
release=https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.30.0
if ! command -v kind >/dev/null; then install_tool kind "$kind_url" "$kind_url.sha256sum"; fi
if ! command -v kubectl >/dev/null; then install_tool kubectl "$kubectl_url" "$kubectl_url.sha256"; fi
if ! helm version --short 2>/dev/null | grep -q '^v3\.'; then
  install_tool helm "$helm_url" "$helm_url.sha256sum" "$os-$arch/helm"
  hash -r
fi
if ! command -v kubeseal >/dev/null; then
  install_tool kubeseal "$release/kubeseal-0.30.0-$os-$arch.tar.gz" "$release/sealed-secrets_0.30.0_checksums.txt" kubeseal
fi
