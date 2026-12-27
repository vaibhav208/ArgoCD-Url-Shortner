# Local lab record

Run from url-shortener-config. The cluster has one control plane and two workers.
Git supplies the desired state. Argo CD pulls committed changes from the local
Git daemon. The smoke test waits for that exact revision and exercises Nginx,
the API, Redis, the worker and PostgreSQL.

## Phase 3

Install Metrics Server with `kubectl apply -k platform/metrics` on kind only.
The kubelet certificate check is disabled in this lab.
Create lab-logs and apply `kubectl -n lab-logs apply -f platform/logs`.
This collector reads the node's Pod logs through a read-only hostPath.
Keep it separate from app namespaces and use only on trusted lab nodes.

- Run `bash scripts/check.sh` after committing to main. A new frontend ReplicaSet took over from the old one. The init container checked Nginx configuration and the native sidecar reported Frontend reachable.
- Run `kubectl -n dev create job --from=cronjob/backup backup-test` with a fresh name. The manual job found the links table in the archive. Daily dumps run at 02:15 India time. Both PVCs are local to kind and cannot survive cluster deletion.
- Compare `kubectl top pods -n dev` with `kubectl get hpa -n dev`. Metrics took about 45 seconds to appear. The API was Burstable and measured 10% CPU utilization against a 70% target. Argo CD ignores API replica count so the HPA controls it.

Why can a Pod be Running before it is Ready? What happens to a backup if the node fails? Why does changing a Pod template create another ReplicaSet?

## Phase 4

Install Helm 3 and run `bash scripts/traffic.sh` on a new lab before bootstrapping Argo CD apps.
The Gateway listener routes gateway.localhost on port 8880. Traefik also watches
the short.localhost Ingress on 8443. The certificate is self-signed. The route
test trusts only the certificate read from this cluster for this request.

Run `bash scripts/egress.sh` to compare allowed and blocked requests. Squid
allows example.com and www.example.com. Other links can still be shortened but
their title can be empty. The policy restricts API traffic to DNS, PostgreSQL,
Redis and Squid. Recheck enforcement when changing network providers.

## Phase 5

The root Application combines a Helm chart with a values file from a second
source referencing the same Git repo. The shortener AppProject scopes app
destinations. The root controls the dev Application and an ApplicationSet for
staging and prod. Inspect `kubectl -n argocd get app,applicationset,appproject`.
The project denies automatic production sync for 15 minutes on Sundays at 03:00 India time.
The ApplicationSet preserves workloads when a generated Application is deleted.
Argo CD restored worker replicas to one after a manual scale to two. Check
the tracking annotation with `kubectl -n dev describe deployment worker`.
