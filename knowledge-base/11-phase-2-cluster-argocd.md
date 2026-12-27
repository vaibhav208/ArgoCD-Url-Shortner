# Phase 2: cluster and Argo CD

## 2.1 Revision: what is in the cluster
| Node | Runs |
|---|---|
| `gitops-control-plane` | API server, etcd, scheduler, controller manager |
| `gitops-worker`, `gitops-worker2` | Your application Pods |

In kind, each node is a Docker container. Every node runs a kubelet, kube-proxy and the CNI plugin.

A request flows like this: `kubectl` -> API server -> saved in etcd -> a controller creates Pods -> the scheduler picks a node -> the kubelet starts them.

```bash
kubectl get nodes -o wide
kubectl get pods -n kube-system
docker ps
```

## 2.2 Create the cluster
File: `url-shortener-config/cluster/kind-config.yaml`

```bash
kind create cluster --name gitops --config cluster/kind-config.yaml
```

`extraPortMappings` forwards `127.0.0.1:8880` and `127.0.0.1:8443` to node ports 30080 and 30443. Traefik will use them in phase 4. They can only be set when the cluster is created.

## 2.3 Install Argo CD 3.6.7
```bash
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.7/manifests/install.yaml
```

| Part | Meaning |
|---|---|
| `v3.6.7` in the URL | A pinned version, so a rebuild gives the same result |
| `--server-side` | The API server merges the changes; needed because some Argo CD definitions are very large |
| `--force-conflicts` | Take ownership of fields another tool set |

## 2.4 Components and login

| Pod | Job |
|---|---|
| `argocd-server` | UI and API |
| `argocd-repo-server` | Fetches Git, renders YAML |
| `argocd-application-controller` | Compares and syncs (a StatefulSet) |
| `argocd-applicationset-controller` | Generates Applications |
| `argocd-redis` | Cache |
| `argocd-dex-server` | SSO login |
| `argocd-notifications-controller` | Notifications |

Open a tunnel and leave it running:
```bash
kubectl -n argocd port-forward svc/argocd-server 8090:443
```

In a second terminal, show the first password (keep it private):
```bash
argocd admin initial-password -n argocd
```

Browser: https://localhost:8090 (accept the self-signed certificate warning), user `admin`.

CLI:
```bash
argocd login localhost:8090 --username admin --insecure
```

Then change the password and remove the initial one:
```bash
argocd account update-password
```
```bash
kubectl -n argocd delete secret argocd-initial-admin-secret
```

## Pausing and removing
| Command | Meaning |
|---|---|
| `docker stop gitops-control-plane gitops-worker gitops-worker2` | Pause the cluster |
| `docker start gitops-control-plane gitops-worker gitops-worker2` | Resume it |
| `kind delete cluster --name gitops` | Delete it and everything in it |
