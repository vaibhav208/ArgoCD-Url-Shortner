# URL shortener GitOps lab

[Application source](https://github.com/vaibhav208/url-shortener) · [Knowledge base](knowledge-base/README.md) · [Progress](knowledge-base/08-phases.md)

## Start the local lab

Run from a clean checkout of this repo on main with Docker running, Compose
2.24.4+, Bash, Python 3, curl, OpenSSL, tar and a configured Git identity.

```bash
bash scripts/setup.sh
```

When verification passes, open http://gateway.localhost:8880/.
Setup clones the app into `../url-shortener` if missing, prepares the local
cluster and registry, and tests dev, staging and prod on this machine.
It switches kubectl to kind-gitops and may commit encrypted credentials locally.
See [first run and recovery](knowledge-base/17-setup.md) before reusing an existing cluster.

## Local delivery

Argo CD watches the local config checkout through a read-only Git server.
Application images live at localhost:5001. No cloud registry or hosted CI is
required. Commit application changes first, then run these commands from here.

```bash
bash scripts/deliver.sh dev
bash scripts/deliver.sh staging
bash scripts/deliver.sh prod
python3 scripts/verify-local.py
```

See [local delivery](knowledge-base/16-local-delivery.md) for prerequisites,
troubleshooting, registry storage and rollback.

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

## Recovery with the original sealing key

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

The bootstrap configures the local registry for each node, publishes the
versions selected in the overlays and starts the local Git server. The separate
dev-v1 images support the isolated lab exercises. The local Git and registry
containers are for a trusted kind network only.

To restore an empty primary database set from a snapshot, run
`bash scripts/restore-snapshot.sh ../.lab-backup/snapshot.REPLACE gitops`
before creating links. The default restore target remains the rebuild cluster.
The restore checks each database and refuses to import over existing links.

## Layout and changes

- base holds shared resources. overlays selects images, namespace, sealed settings and dev routes.
- bootstrap/root.yaml renders fleet with bootstrap/environments.yaml. The Helm chart creates a project, dev Application and ApplicationSet for staging and prod.
- platform holds cluster services. experiments contains isolated release and plugin labs.
- scripts/deliver.sh tests committed code and updates the chosen overlay. Argo CD syncs, repairs drift and prunes removed resources.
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
cluster and deploys staging from the local Git server. It requires the backup key and
local images. It leaves your kubectl context alone. To inspect
the drill use a temporary kubeconfig from `kind get kubeconfig --name shortener-dr`.
Deleting a kind cluster destroys node-local volumes.
