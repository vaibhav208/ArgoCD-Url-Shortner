# GitHub delivery, identity and recovery

The [application](https://github.com/vaibhav208/url-shortener) contains the code and Compose test.
The [configuration repository](https://github.com/vaibhav208/ArgoCD-Url-Shortner) contains the platform scripts, Helm fleet, Kustomize overlays and learning notes.

```mermaid
flowchart TD
  App[Application repo] --> Build[Local ARM64 builds]
  Build --> Nodes[kind node image caches]
  Git[Configuration repo main] --> Root[Argo CD root]
  Root --> Dev[dev]
  Root --> Set[ApplicationSet]
  Set --> Stage[staging]
  Set --> Prod[prod]
  Browser --> Traefik --> Frontend --> API
  API --> PostgreSQL
  API --> Redis --> Worker --> PostgreSQL
  API --> Squid --> Example[Approved websites]
```

## What was tested

- Authenticated through bundled Dex in Chrome as student@lab.invalid. The only visible Application was shortener-dev. The scoped role can read dev and logs. The admin login is separate. Use `bash scripts/identity.sh` only on this dedicated lab because it changes the Argo CD URL and RBAC policy. Start the UI tunnel on 8090, install playwright-core for Node, then run `node scripts/test-identity.cjs` to check the student session.
- The live API credentials in all three namespaces and the original staging recovery database were rotated. The offline rotation script requires the local Git source, both original clusters online and kubeseal. Never publish a recovery key. The backup uses AES-GCM with a dedicated macOS Keychain item. Recovery on another Mac requires an independent protected copy of that key.
- `bash scripts/proxy.sh` exposed only the version endpoint on a temporary loopback port. A different API path returned 403.
- `bash scripts/pipeline-test.sh` exercised local review branches in a temporary clone. The two Actions workflows are manual. GitHub package publishing, private registry pulls, webhook delivery and PR approval enforcement remain unverified.

## Rebuild sequence

Run from the config checkout on the original Mac. Use Docker, Helm 3, kind, kubectl, Swift and Python 3. Keep the sibling app checkout present. A rebuild must have enough Docker memory for three nodes. Pause unused clusters if needed.

1. Run `bash scripts/snapshot.sh` on the primary lab during a quiet period. Save its printed directory. The archives contain application data.
2. Run `bash scripts/rebuild.sh` for a new cluster named rebuild. The control plane also schedules workloads to fit the three Redis HA replicas. Argo CD runs two server and two repository server replicas. This is a single-host exercise.
3. Run `bash scripts/drain.sh` before adding any links. It verifies empty databases, evicts workloads, checks server availability, uncordons the worker and waits for recovery. Local volumes stay pinned to the node.
4. Run `bash scripts/restore-snapshot.sh ../.lab-backup/snapshot.REPLACE` using the actual directory. The restore refuses populated tables and verifies all three row counts.
5. Run `bash scripts/upgrade.sh`. Traefik chart 37.1.1 was upgraded to 37.2.0 and rolled back. HTTPS Ingress and the HTTP Gateway passed at each stage.
6. Optionally run `bash scripts/mesh.sh /absolute/path/to/istio-1.28.3/manifests/charts` from the official Istio release. In mesh-lab, the sidecar client received 200 and the plaintext client was rejected by strict mTLS.
7. Run the following in a separate Bash subshell to select the GitHub source and validate the recovery cluster.

```bash
(
  set -e
  source scripts/rebuild-env.sh
  kubectl apply -f bootstrap/root.yaml -f bootstrap/revision.yaml
  bash scripts/check-all.sh
)
```

The recovery ports are 18880 and 18443. The primary ports stay at 8880 and 8443.
The exercise restored 31 stored links before the smoke tests wrote their own records.
To pause the lab use `docker stop rebuild-worker rebuild-worker2 rebuild-control-plane`.
To resume use `docker start rebuild-control-plane rebuild-worker rebuild-worker2`.
