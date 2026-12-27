# Local delivery with kind and a Docker registry

The application repo supplies the code. The config repo supplies the desired state.
Both are local Git checkouts. Argo CD follows main through a read-only Git daemon
on the kind network. GitHub can hold a copy, but a local release requires no push to GitHub.

```text
app HEAD -> Docker build -> isolated Compose test -> localhost:5001/shortener
                                                       |
config main <- dev overlay selects the tested commit tag
    |
Argo CD -> dev -> staging -> prod (one explicit promotion at a time)
```

## Deploy

Commit application edits first. Run from the config checkout on main with
Docker Desktop, Compose supporting !override, kind, kubectl, Bash and Python 3.

```bash
bash scripts/deliver.sh dev
bash scripts/deliver.sh staging
bash scripts/deliver.sh prod
python3 scripts/verify-local.py
```

Dev builds a Git archive of the committed application, reuses matching registry
tags when available and tests the images through Nginx on a temporary port.
Only a passing build is published. Use a new app commit for a new build.
Each promotion checks the previous environment, copies the three image references,
validates the manifests, commits the target overlay locally and waits for Argo CD.
The smoke test creates a sample link and verifies a redirect and one click.
The digest check compares the running containers with the local registry.
Tags are mutable, so keep this registry on a trusted machine.

## Why localhost works

Docker publishes the registry on 127.0.0.1:5001. A kind node has its own loopback.
The hosts.toml file inside each node tells containerd to use shortener-registry:5000
for that registry. The named Docker volume shortener-images retains image layers
across registry container restarts. The registry uses plain HTTP on the trusted
Docker network. Do not expose it to the LAN.

```bash
curl -fsS http://127.0.0.1:5001/v2/shortener/api/tags/list
kubectl --context kind-gitops -n dev get pods -o wide
docker logs shortener-registry --tail=10
```

After a Docker restart run `bash scripts/local-registry.sh` and `bash scripts/local.sh`.
The Git server exposes repository history to containers on the kind network.
Keep plaintext secrets outside both repositories. This setup is local, not air-gapped.
Fresh installations still download dependencies and the title test requests example.com.

## Roll back

Revert the local overlay commit on main. Argo CD will reconcile to the prior
references. Keep earlier images in the registry. If a tag is missing, run
`bash scripts/publish-local.sh COMMIT_SHA` with the matching app commit.
