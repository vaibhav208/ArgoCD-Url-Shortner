# Commands and their meaning

Pattern: `kubectl <verb> <resource> <name> -n <namespace>`

In this project, application changes go through Git. `kubectl` is mostly for **looking and troubleshooting**. The few commands that change things are marked, and are for setup or experiments.

## Look

| Command | Meaning |
|---|---|
| `kubectl get pods` | List Pods in the current namespace |
| `kubectl get pods -A` | In all namespaces |
| `kubectl get pods -o wide` | Also show node and IP |
| `kubectl get deploy api -o yaml` | Full definition of one object |
| `kubectl get pods -w` | Watch changes live |
| `kubectl get pods -l app=api` | Filter by label |
| `kubectl describe pod <name>` | Details and recent events; first stop when something fails |
| `kubectl get events --sort-by=.lastTimestamp` | What happened recently |
| `kubectl explain deployment.spec` | Built-in documentation for fields |
| `kubectl api-resources` | All object types |

## Troubleshoot

| Command | Meaning |
|---|---|
| `kubectl logs <pod>` | Container output |
| `kubectl logs <pod> -f` | Follow live |
| `kubectl logs <pod> --previous` | Output of the crashed container before restart |
| `kubectl exec -it <pod> -- sh` | Shell inside a container |
| `kubectl port-forward svc/api 8080:80` | Reach a Service from your machine |
| `kubectl debug -it <pod> --image=busybox` | Attach a temporary debugging container |
| `kubectl top pods` | CPU and memory (needs Metrics Server) |
| `kubectl auth can-i list pods` | Check your permissions |

## Cluster and context

| Command | Meaning |
|---|---|
| `kubectl config get-contexts` | Which clusters you can talk to |
| `kubectl config use-context kind-gitops` | Switch cluster |
| `kubectl config set-context --current --namespace=dev` | Set the default namespace |
| `kubectl cluster-info` | Where the API server is |
| `kubectl get nodes` | List nodes |

## Change (setup and experiments only)

| Command | Meaning |
|---|---|
| `kubectl apply -f file.yaml` | Create or update from a file |
| `kubectl apply -k overlays/dev` | Apply a Kustomize folder |
| `kubectl diff -f file.yaml` | Preview what would change |
| `kubectl delete -f file.yaml` | Delete what the file defines |
| `kubectl create namespace argocd` | Create a namespace |
| `kubectl scale deploy api --replicas=3` | Change replica count by hand |
| `kubectl rollout status deploy/api` | Follow an update |
| `kubectl rollout history deploy/api` | Past revisions |
| `kubectl rollout undo deploy/api` | Roll back by hand (Argo CD self-heal would undo this) |
| `kubectl cordon <node>` | Stop scheduling onto a node |
| `kubectl drain <node> --ignore-daemonsets` | Evict Pods from a node |
| `kubectl taint nodes <node> key=value:NoSchedule` | Repel Pods from a node |

## Other tools

| Command | Meaning |
|---|---|
| `kind create cluster --name gitops --config kind-config.yaml` | Create the local cluster |
| `kind delete cluster --name gitops` | Delete it |
| `kind load docker-image <image> --name gitops` | Copy a local image into the cluster |
| `docker build -t <name> .` | Build an image |
| `docker compose up --build` | Run the whole app locally |
| `kubectl kustomize overlays/dev` | Show the final YAML without applying |
| `argocd login <server>` | Log in to Argo CD |
| `argocd app list` | List applications |
| `argocd app get <app>` | Status of one application |
| `argocd app diff <app>` | Git compared with the cluster |
| `argocd app sync <app>` | Apply Git to the cluster now |
| `argocd app history <app>` | Past deployments |
| `argocd app rollback <app> <id>` | Go back (only with automated sync off) |
