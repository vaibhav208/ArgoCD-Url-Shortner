# Delivery, security and recovery

## From Git to three namespaces

In url-shortener-config run `bash scripts/check-all.sh`. It renders the overlays,
asks the API server to validate them, waits for Argo CD at the committed revision,
uses random local ports for link tests, checks proxy enforcement and tests both routes.
The ApplicationSet owns staging and prod. Each namespace has its own database,
backup storage, quota and HPA. A manual change to worker replicas was repaired.
A temporary ConfigMap disappeared after its definition was removed from main.

Promotion copies image references. Test a promotion on a branch with
`python3 scripts/promote.py staging`, inspect the diff, then repeat for prod.
The manual GitHub workflow in the application repository is a draft.
Its Compose test and six rendered registry references per environment were
tested locally. Remote Actions, tokens, private registry pulls, webhooks and
review enforcement have not been exercised. Local main syncs without PR review.

## Security and availability

Sealed Secrets encrypts for the controller and binds ciphertext to name and namespace.
The controller key backup is in the workspace outside Git under .lab-backup.
AES-GCM protects the file. The encryption key lives in the local macOS Keychain. Move a protected copy to
separate storage before relying on this lab for recovery. The practice passwords were rotated for all Kubernetes environments. Sealing is separate from password rotation.

The observer role allows listing Pods and denies Secret reads. Verify with
`kubectl auth can-i list pods -n dev --as=observer --as-group=shortener-observers`
and repeat for get secrets. Workloads do not mount API tokens. Namespace
admission enforces baseline. The API uses a non-preempting PriorityClass,
a disruption budget and two or three replicas. Spread uses pod-template-hash
to count each revision independently. Check `kubectl get pods -A -l app=api -o wide`.
One API replica landed on each worker per environment. DB and Redis are singletons.

## Operations walkthrough

- Run `bash scripts/restore-test.sh` to take a new dump, mount archives read-only and restore into an isolated server on localhost. The first restore returned 15 rows. The original database was unchanged.
- Run `bash scripts/operations.sh` for Prometheus and Argo Rollouts. Prometheus retention is six hours on ephemeral storage.
- In release-lab, active and preview Services initially select different revisions during a blue-green update. Promotion changes the active selector. In the canary test a synthetic HTTP server responds 500. Prometheus reported a failure ratio of 1. The Rollout aborted and returned to Healthy after reapplying stable. This exercise does not send real shortener traffic through a canary.
- Run `bash scripts/extensions.sh` to add the revision plugin, SealedSecret health check and cluster-internal notification receiver. Compare `kubectl -n release-lab get cm build-info -o yaml` with `kubectl -n release-lab logs deploy/receiver`. A matching commit and HTTP 204 confirm delivery.
- Run `bash scripts/recovery.sh` to create a second single-node kind cluster, restore the controller key, install Argo CD and sync staging from local Git by default. The fresh database passed the link test. This checks independent controllers using the same Git source. It does not recreate every platform service or restore the primary database.

## Interview practice

1. Why can a Synced Application remain Progressing? Resource convergence and readiness are separate. Check rollout status, events and HPA metrics.
2. How does a PDB differ from a rolling strategy? A PDB limits voluntary evictions. Deployment strategy governs a rollout.
3. Why would restoring Git alone fail? Database files, the decryption key and external images require independent recovery.
4. What should a failed canary do? Stop promotion, preserve stable traffic and capture the measurement before reverting the change in Git.
5. How does network policy complement Squid? It blocks a direct connection while Squid evaluates the approved destination.

## Failure drill

Run `bash scripts/failure-lab.sh` after installing the revision plugin. It creates
a temporary namespace, captures a real startup exception, fixes an unavailable
image and checks that the Application finalizer removes its ConfigMap before
namespace cleanup. A temporary PreferNoSchedule taint on gitops-worker matched
the API toleration and was removed. The initial drain was a dry run. A later recovery drill actually drained a worker before restoring its databases.

The sole orphan warning in dev was shortener-tls. The resource tree confirmed
that both sealed credentials were healthy. The project ignores only the named
cert-manager output Secret. Other untracked resources still trigger warnings.

## Final checks

An isolated deny window held the revision plugin Application OutOfSync with its
ConfigMap absent. Clearing the window allowed the ConfigMap to appear. The
finalizer cleaned up the resource and the temporary project and namespace were
removed. A repeat blue-green drill used a fresh revision label to prevent a
fast switch back to an existing ReplicaSet. Both canary experiments failed
analysis at a ratio of 1 and returned to Healthy after restoring stable.

The rebuild drill drained and uncordoned rebuild-worker before restoring 17 dev, 7 staging and 7 prod links from encrypted snapshots. The primary database volumes stayed in place.
