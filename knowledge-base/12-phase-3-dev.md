# Phase 3 · First Git deployment

The local config repository is [url-shortener-config](../README.md).
GitHub can wait because Argo CD already has a reachable Git server. The
`shortener-config-git` Docker container serves the config repository read-only.
The repo server inside Kubernetes cannot use your Mac's filesystem path.

## Trace a sync

1. `scripts/local.sh` substitutes the local Git URL in `bootstrap/root.yaml` at runtime. The root in argocd renders fleet, whose dev Application creates the dev namespace.
2. Argo CD renders `overlays/dev` from main. Kustomize combines base resources with dev tags and practice credentials. Generated names change when settings change, updating Pod references. The current overlays use Sealed Secrets. Base64 alone provides no secrecy.
3. Wave 0 creates Services, settings, Redis and PostgreSQL. The db StatefulSet gets a volume through the default StorageClass. Its headless Service points to the database Pod.
4. Wave 1 runs the migration as a Sync hook after the database is ready. A successful Job is cleaned up. The SQL can run again safely.
5. Wave 2 starts API, worker and frontend Deployments. Each manages a ReplicaSet which maintains Pods. Nginx resolves api through cluster DNS. The API readiness probe checks the links table. Liveness checks the process.

## Follow the evidence

Run from the config checkout with context kind-gitops.

```sh
git log -1 --oneline
kubectl -n argocd get application shortener-dev -o jsonpath='{.status.sync}'
kubectl -n dev get deploy,rs,pod,svc,sts,pvc
kubectl -n dev get endpointslices
kubectl -n dev get events --sort-by=.metadata.creationTimestamp
kubectl -n dev logs deploy/worker --tail=10
```

Synced means the rendered resources match. Healthy describes observed readiness.
Test actual traffic using the [smoke test instructions](../README.md).
The first run returned Example Domain, a 302 redirect and one worker-counted click.

## Next exercise

Set frontend replicas to two with a dev overlay patch, commit on main and
watch `kubectl -n dev get pods -w`. Compare the ReplicaSet before and after.
Then change the frontend image tag using the README and observe a rolling
update. Revert the exercise through Git.

- Why does scaling keep the same ReplicaSet while changing the image creates another?
- Why can the API be alive while it is unable to serve requests?
- What would happen if the database migration ran before the StatefulSet?
