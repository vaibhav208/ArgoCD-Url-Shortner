# Roadmap, gaps and setup needs

The full checklist is in [argocd-gitops-delivery.md](../argocd-gitops-delivery.md).

## Stages

1. Understand the app and run it with Docker
2. Cluster and Argo CD
3. Kubernetes objects, one at a time through Git
4. Traffic: reverse proxy, Ingress and egress
5. Argo CD in depth
6. Environments and pipeline
7. Security and scheduling
8. Releases and operations

Each step is: concept, hands-on task, test, a few interview questions.

## Topics the checklist does not name yet (proposed)

| Topic | Fits in stage |
|---|---|
| Labels, selectors, annotations | 3 |
| Rolling update settings and rollback | 3 |
| Init containers and sidecars | 3 |
| QoS classes and LimitRange | 3 |
| TLS with cert-manager | 4 |
| Sync windows, finalizers, resource tracking, orphaned resources | 5 |
| Pod Security Admission | 7 |
| PriorityClass and topology spread | 7 |
| CRDs, operators and admission control | 8 |
| Installing and viewing Prometheus | 8 |

## Limits

No single project covers all of Kubernetes. A local cluster will not give real practice with cloud load balancers, cloud storage and identity, node autoscaling, or `kubeadm` installation and upgrades. These can be covered as theory.

## Things to get right early

- **Ingress access:** add `extraPortMappings` to the kind config before creating the cluster.
- **Image architecture:** this Mac is `arm64`, so the pipeline must build `arm64` images.
- **Webhooks:** GitHub cannot reach a laptop cluster without a tunnel; polling works without one.
- **Metrics Server on kind:** usually needs `--kubelet-insecure-tls`.
- **Argo CD version:** pin a version in place of `stable`.

## What you need

- Docker running, with enough memory for several nodes (8 GB or more is a comfortable target)
- `kubectl` v1.36.1, `kind` v0.33.0 and `argocd` CLI v3.6.7 (all installed)
- A GitHub account and two repositories
- API and worker language: Python, with FastAPI for the API
