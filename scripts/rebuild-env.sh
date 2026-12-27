# Source only in a dedicated Bash subshell.
export KIND_CLUSTER=rebuild CONTEXT=kind-rebuild HTTP_PORT=18880 HTTPS_PORT=18443
export KUBECONFIG="$(mktemp)"
trap 'rm -f "$KUBECONFIG"' EXIT
kind get kubeconfig --name rebuild > "$KUBECONFIG"
