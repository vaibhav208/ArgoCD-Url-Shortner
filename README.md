# URL shortener GitOps lab

[Application source](https://github.com/vaibhav208/url-shortener) · [Knowledge base](knowledge-base/README.md) · [Progress](knowledge-base/08-phases.md)

Keep this repo next to the application checkout named `url-shortener`.
The examples use `git clone https://github.com/vaibhav208/ArgoCD-Url-Shortner.git url-shortener-config`.
Run commands from here with Docker, kind, kubectl, Helm 3, Git, Python 3 and Bash.
The lab is local. Even prod runs in a namespace on the same laptop.

## GitHub deployment

The primary lab follows main in [ArgoCD-Url-Shortner](https://github.com/vaibhav208/ArgoCD-Url-Shortner).
The local checkout is named url-shortener-config. Push a reviewed change before
running the checks against the hosted source. The cluster still uses locally
loaded ARM64 images. See [the recovery and identity lab](knowledge-base/15-rebuild.md).

## Existing installation

```bash
kubectl --context kind-gitops -n argocd get apps
bash scripts/check-all.sh
```

The checks create a link in each database and exercise the proxy and routes.
Use http://gateway.localhost:8880 or run the following tunnel and open
http://127.0.0.1:8081. The Ingress at https://short.localhost:8443 uses a
self-signed certificate. The route test verifies it against the cluster copy.

```bash
kubectl --context kind-gitops -n dev port-forward svc/frontend 8081:8080
```

For Argo CD use `kubectl --context kind-gitops -n argocd port-forward svc/argocd-server 8090:443`
and open https://localhost:8090. Keep admin credentials private.

## Fresh kind installation

The six SealedSecrets are tied to the local controller. Restore the private
key backup to ../.lab-backup/keys.enc first. This recovery path requires Swift and the original macOS Keychain item. Never commit or publish key material.
A fresh database starts empty. The controller key restores credentials only.

```bash
kind create cluster --name gitops --config cluster/kind-config.yaml
kubectl --context kind-gitops create namespace argocd
kubectl --context kind-gitops apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.7/manifests/install.yaml
bash scripts/bootstrap.sh
bash scripts/operations.sh
bash scripts/extensions.sh
```

The bootstrap installs cluster dependencies and builds local dev-v1 images.
The default source is GitHub. For an offline exercise, export GIT_SOURCE=local
before bootstrap. This serves committed main read-only inside Docker's kind
network. Use it only on a trusted lab network because containers there can read
the repository history. To switch back, unset GIT_SOURCE and apply both
bootstrap/root.yaml and bootstrap/revision.yaml.

To restore an empty primary database set from a snapshot, run
`bash scripts/restore-snapshot.sh ../.lab-backup/snapshot.REPLACE gitops`
before creating links. The default restore target remains the rebuild cluster.
The restore checks each database and refuses to import over existing links.

## Layout and changes

- base holds shared resources. overlays selects images, namespace, sealed settings and dev routes.
- bootstrap/root.yaml renders fleet with bootstrap/environments.yaml. The Helm chart creates a project, dev Application and ApplicationSet for staging and prod.
- platform holds cluster services. experiments contains isolated release and plugin labs.
- scripts/images.sh builds the sibling working tree. Use a fresh tag, e.g. `bash scripts/images.sh dev-v2`, then update dev tags and commit on main. Argo CD syncs, repairs drift and prunes removed resources.
- Run `python3 scripts/promote.py staging`, review the diff and commit. Repeat with prod after checking staging. Promotion reuses image references. Review Git diffs carefully, including patches.
- scripts/seal.sh requires kubeseal and existing Secrets. It reseals without changing database passwords. Earlier commits and Compose contain disposable practice passwords. Rotate credentials before any shared use.

## Operations drills

```bash
bash scripts/restore-test.sh
bash scripts/release-test.sh
bash scripts/recovery.sh
```

Restore-test restores a fresh dev dump into an isolated temporary PostgreSQL server.
Release-test uses synthetic HTTP traffic in release-lab. It resets the active color before each run. Recovery creates or reuses a separate single-node shortener-dr
cluster and deploys staging from GitHub. It requires the backup key and
local images. It leaves your kubectl context alone. To inspect
the drill use a temporary kubeconfig from `kind get kubeconfig --name shortener-dr`.
Deleting a kind cluster destroys node-local volumes.

## Optional hosted image workflow

The application repo contains a manual Actions workflow. Before running it,
configure CONFIG_REPO_TOKEN scoped to config contents,
configure registry pull access in all namespaces, and grant Argo CD repo access.
Update both root source URLs and the Helm repo parameter if needed, then apply
bootstrap/root.yaml. Keep local Git running until the switch is verified.
The workflow has not run on GitHub. PR review gates and private webhooks require
separate hosting setup. Never expose the local Git daemon or admin port.
