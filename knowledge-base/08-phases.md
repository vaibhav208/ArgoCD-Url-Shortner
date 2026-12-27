# Project phases

We do one step at a time, in order. Tick a step only after you have run and tested it.
This follows the stages in [argocd-gitops-delivery.md](../argocd-gitops-delivery.md), with a setup phase and the [proposed topics](07-roadmap-and-coverage.md) added.

## Phase 0: Setup
- [x] 0.1 Check Docker, `kubectl`, Python and Git; install `kind` and the `argocd` CLI
- [x] 0.2 Create the app repo on GitHub

**Done when:** every tool prints its version.

## Phase 1: Build the app and run it with Docker
- [x] 1.1 Concepts: GitOps, why Argo CD, push vs pull
- [x] 1.2 API: shorten and redirect, stored in memory
- [x] 1.3 Add PostgreSQL
- [x] 1.4 Add Redis and the worker for click counts
- [x] 1.5 Add page title fetching
- [x] 1.6 Frontend with Nginx as reverse proxy
- [x] 1.7 Dockerfiles and Docker Compose

**Done when:** you can shorten a link, click it and see the count rise, all through Compose.

## Phase 2: Cluster and Argo CD
- [x] 2.1 Kubernetes revision: cluster, nodes, control plane
- [x] 2.2 Create the kind cluster, with `extraPortMappings` for Ingress
- [x] 2.3 Install a pinned Argo CD version
- [x] 2.4 Argo CD components, UI and CLI
- [x] 2.5 Create and publish the config repo on GitHub

**Done when:** you can log in to Argo CD from the browser and the CLI.

The [dev lab](12-phase-3-dev.md) also uses overlays and sync waves from phase 5. Authenticated Chrome and CLI sessions both listed the Applications. See the [lab record](13-lab.md).

## Phase 3: Kubernetes objects through Git
- [x] 3.1 Namespace and Pod, with the first Argo CD `Application`
- [x] 3.2 Labels, ReplicaSet, Deployment, rolling update
- [x] 3.3 Service, DNS, kube-proxy
- [x] 3.4 ConfigMap and Secret (practice values only)
- [x] 3.5 PostgreSQL: StatefulSet, PV, PVC, StorageClass
- [x] 3.6 Deploy Redis, API and worker
- [x] 3.7 Init containers and sidecars
- [x] 3.8 Job for migration, CronJob for backups
- [x] 3.9 DaemonSet for logs
- [x] 3.10 Probes, requests, limits, QoS, LimitRange
- [x] 3.11 Metrics Server and HPA

**Done when:** the whole app runs in the cluster, deployed from Git.

## Phase 4: Traffic
- [x] 4.1 Ingress with Traefik
- [x] 4.2 The same routes with Gateway API
- [x] 4.3 TLS with cert-manager
- [x] 4.4 Squid egress proxy
- [x] 4.5 NetworkPolicy for ingress and egress

**Done when:** the app opens in your browser, and the API reaches the internet only through Squid.

## Phase 5: Argo CD in depth
- [x] 5.1 Sync and health, automated sync, prune, self-heal
- [x] 5.2 Sync options, ignoring differences, resource tracking
- [x] 5.3 Kustomize overlays
- [x] 5.4 Helm and multiple sources
- [x] 5.5 Sync phases, waves, hooks
- [x] 5.6 App-of-apps and ApplicationSet
- [x] 5.7 Sync windows, finalizers, orphaned resources

**Done when:** one root Application recreates all the others.

## Phase 6: Environments and pipeline
- [x] 6.1 dev, staging, prod with resource quotas
- [x] 6.2 Local read-only Git and loopback registry
- [x] 6.3 Test and publish the three application images locally
- [x] 6.4 Update the dev tag from the application commit
- [x] 6.5 Promote through staging and prod using local Git commits

**Done when** the same tested images run in all three namespaces. See [local delivery](16-local-delivery.md).
Hosted Actions, webhooks and GitHub PRs are outside the local lab.

## Phase 7: Security and scheduling
- [x] 7.1 Sealed Secrets, and back up its key
- [x] 7.2 ServiceAccounts, RBAC, securityContext, Pod Security Admission
- [x] 7.3 Argo CD projects, users, RBAC, SSO
- [x] 7.4 Taints, tolerations, affinity, topology spread
- [x] 7.5 PriorityClass and PodDisruptionBudget

**Done when:** no plain secret is in Git, and each user has only the access they need.

## Phase 8: Releases and operations
- [x] 8.1 Prometheus
- [x] 8.2 Argo Rollouts: blue-green, then canary with automatic abort
- [x] 8.3 Notifications, custom health checks, config management plugins
- [x] 8.4 CRDs, operators, admission control
- [x] 8.5 High availability, scaling, metrics, backup, upgrades
- [x] 8.6 Multiple clusters
- [x] 8.7 Rebuild everything from Git on a new cluster
- [x] 8.8 Troubleshooting and interview revision

**Done when:** a bad canary is stopped automatically, and the rebuild works.

## Scope of verification

See [operations and recovery](14-operations.md). Checked release steps use isolated synthetic traffic. A second cluster recovered staging. The three-node rebuild recovered all environments. HA was tested on the rebuild cluster and the upgrade drill used Traefik. The local workflow replaces the hosted CI and PR exercises. The project, sync window and observer permissions are configured. The finalizer drill succeeded. A temporary deny window blocked the test Application until removal. A local Dex student login was tested in Chrome. It could see only the dev Application.

## Break-it exercises

| Exercise | After step |
|---|---|
| Deploy an app that crashes on startup | 3.2 |
| Delete a namespace | 3.6 |
| Block egress and find it in the logs | 4.5 |
| Change a resource by hand | 5.1 |
| Push a bad image tag and recover | 6.4 |
| Drain a node | 7.5 |

## Optional labs
- [x] Service mesh (Istio or Linkerd)
- [x] `kubectl proxy` demo
