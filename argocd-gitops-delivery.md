# Project: URL Shortener on Kubernetes with Argo CD

## Goal

Learn Argo CD from zero and revise Kubernetes by building a URL shortener and deploying it to dev, staging and production from Git. Runs on a local cluster, one step at a time.

## The application

Paste a long link, get a short one and see how many times it was clicked. When a link is shortened, the API also fetches the page title.

```
Browser
   |
Ingress / Gateway (Traefik)
   |
Frontend (Nginx reverse proxy) --/api--> API ----> Redis ----> Worker (counts clicks)
                                          |                      |
                                          +----> PostgreSQL <----+
                                          |
                                          +----> Egress proxy (Squid) ----> websites
```

## How delivery works

```
Code change --> GitHub Actions (test, build, push image)
                        |
                        v  updates image tag
                 Config repo (Kustomize: dev / staging / prod)
                        |
                        v  watched by
                     Argo CD --> Kubernetes
```

Changes go through Git. `kubectl` is used to look and troubleshoot (`get`, `describe`, `logs`).

## Tools

Docker, kind, kubectl, Argo CD, Kustomize, GitHub Actions, GitHub Container Registry, Traefik, Squid, Sealed Secrets, Prometheus, Argo Rollouts.

## Setup and progress

Use the [cluster guide](knowledge-base/11-phase-2-cluster-argocd.md) and [verified progress tracker](knowledge-base/08-phases.md). The stages below describe the syllabus.

## Stages

Each step is: concept, hands-on task, then a few interview questions.

### 1. Understand the app and run it with Docker
- What GitOps is, why Argo CD, push vs pull
- Build the frontend, API and worker
- Run everything with Docker Compose

### 2. Cluster and Argo CD
- Kubernetes basics: cluster, nodes, control plane
- Create the cluster and install Argo CD
- Argo CD architecture: API server, repo server, application controller, Redis
- UI and `argocd` CLI

### 3. Kubernetes objects, one at a time through Git
- Namespace, Pod, Deployment, ReplicaSet (with the first Argo CD `Application`)
- Service, DNS and kube-proxy
- ConfigMap and Secret (practice values only until Sealed Secrets)
- StatefulSet, PV, PVC and StorageClass for PostgreSQL
- Job for database migration, CronJob for backups
- DaemonSet for log collection
- Probes, requests and limits, HPA (needs Metrics Server)

### 4. Traffic: reverse proxy, Ingress and egress
- Nginx as a reverse proxy
- Ingress with Traefik as the controller
- The same routes with Gateway API
- NetworkPolicy for ingress and egress (remember to allow DNS)
- Squid egress proxy that allows approved sites and blocks private addresses (SSRF protection)

### 5. Argo CD in depth
- Sync and health status, automated sync, prune, self-heal
- Sync options and ignoring differences
- Kustomize overlays, Helm and multiple sources
- App-of-apps and ApplicationSet
- Sync phases, waves and hooks

### 6. Environments and pipeline
- dev, staging and prod with resource quotas
- Private repositories and webhooks
- Pipeline builds the image and updates the dev tag
- Promote the same image to staging and prod by pull request

### 7. Security and scheduling
- Sealed Secrets
- ServiceAccounts, Kubernetes RBAC and securityContext
- Argo CD projects, users, RBAC and SSO
- Taints, tolerations, affinity and PodDisruptionBudget

### 8. Releases and operations
- Canary and blue-green with Argo Rollouts, aborting on Prometheus error rate
- Notifications, custom health checks, config management plugins
- High availability, scaling, metrics, backup and upgrades
- Multiple clusters
- Troubleshooting and interview revision

### Optional, later
- Sidecar proxy with a service mesh (Istio or Linkerd)
- `kubectl proxy` demo

## Break-it exercises

- Push a bad image tag and recover.
- Change a resource by hand and watch what Argo CD does.
- Delete a namespace and watch what happens.
- Deploy an app that crashes on startup.
- Block egress and find the failure from the logs.
- Drain a node.

## Done when

- A code change reaches dev without any manual `kubectl`.
- Production changes only through a reviewed pull request.
- The API can reach the internet only through the egress proxy.
- A bad canary is stopped automatically.
- The setup can be rebuilt from Git on a new cluster (database data and the Sealed Secrets key need separate backups).

## Interview talking points

- Push-based and pull-based deployment.
- Why `git revert` is preferred: `argocd app rollback` is unavailable while automated sync is on.
- Ingress and Gateway API, and why an Ingress needs a controller.
- Why a standard NetworkPolicy cannot filter by domain name.
- How secrets are handled in GitOps.
- App-of-apps and ApplicationSet.
