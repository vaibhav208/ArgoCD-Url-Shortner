# One-command setup

Open a terminal in the config repository on main and run `bash scripts/setup.sh`.
Use a dedicated Docker environment for this lab. Setup manages the kind cluster
named gitops, changes the current kubectl context to kind-gitops and uses host
ports 5001, 8880 and 8443. Leave other projects on separate clusters.

## Before running

Use macOS or Linux on arm64 or x86_64 with Docker running, Compose 2.24.4+
(for !override), Bash, Git with user.name and user.email configured, Python 3,
curl, OpenSSL, tar and sha256sum or shasum. Allow internet access for tools,
container images, manifests, charts and the example.com smoke test.
The installer downloads missing kind, kubectl, Helm 3 and kubeseal binaries
into .lab-tools and checks their SHA-256 sums. For subsequent terminal commands
run `export PATH="$PWD/.lab-tools:$PATH"` from the config directory.

## What runs

1. Check for a clean config checkout. Clone the sibling url-shortener repo
   if absent and ensure the app commits pinned in Git are available.
2. Start or create the three-node cluster and install Argo CD if missing.
3. Install Sealed Secrets. Validate both manifests in each environment.
   Empty environments with incompatible ciphertext get new random passwords.
   Only the encrypted manifests enter a local commit. Keep that commit on
   your machine. Each developer has their own controller and registry.
4. Configure routing, build images, run isolated Compose tests and publish
   passing versions to localhost:5001. Argo CD reads local main and deploys
   the three environments. Setup also installs monitoring and rollout tools.
5. Verify all environments, redirect behavior, click processing, proxy rules,
   HTTPS, gateway routing and image digests. Each run creates a test link in
   each environment. Open http://gateway.localhost:8880/ after success.

## Rerun and recovery

Fix the reported error and rerun the same command. Setup reapplies platform
resources and Helm releases. It preserves valid credentials and database
volumes. If validation fails with existing database state, recover the original
controller key before proceeding. Never delete a volume to bypass this check.
For a recovery from backups, use the [recovery procedure](../README.md#recovery-with-the-original-sealing-key)
before starting a new installation. A fresh install does not restore links.

Use [local delivery](16-local-delivery.md) to release subsequent app changes.
The optional identity, service mesh and disaster recovery exercises are separate.
