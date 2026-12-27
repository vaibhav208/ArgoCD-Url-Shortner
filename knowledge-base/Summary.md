# URL Shortener with Argo CD

Imagine changing the text on the home page. You want to try it in dev, test the same build in staging, then release it to prod. You also want to know which version is running and how to go back. This project teaches that process on one computer.

## Start here

1. [How Argo CD works here](18-argocd-flow.md) follows a change from a Git commit to running containers.
2. [Kubernetes file guide](19-kubernetes-files.md) maps each file to its job, dependencies, settings and secrets.
3. [Why we use Squid](20-squid.md) follows a title lookup and explains why a blocked website can still have a short link.

## Two repositories, one local lab

| Repository | What lives there | When to edit it |
| --- | --- | --- |
| [url-shortener](https://github.com/vaibhav208/url-shortener) | Web page, Nginx, Python API, database migration, worker, Dockerfiles and Compose tests | Change what the product does |
| [ArgoCD-Url-Shortner](https://github.com/vaibhav208/ArgoCD-Url-Shortner) | This repository. Scripts, Kubernetes resources, Argo CD configuration and the knowledge base | Change how the product runs or which build is deployed |

Docker runs the three machines of a small Kubernetes cluster as containers. This is called **kind**. Each environment has its own namespace, database, queue and passwords. All three share the same computer and cluster. Here, prod means the final practice environment.

## Run it

Read [setup prerequisites](17-setup.md) first. Use a clean main branch, a configured Git identity and running Docker with Compose. From a directory that can hold both checkouts, run the following once.

```bash
git clone https://github.com/vaibhav208/ArgoCD-Url-Shortner.git url-shortener-config
cd url-shortener-config
bash scripts/setup.sh
```

Already have the config repository? Run only the last command from its root. Setup clones the sibling app if needed, switches kubectl to kind-gitops and may make a local commit containing encrypted settings. Keep that commit local. Each person builds their own images and uses their own cluster keys. Downloads and the title test need internet access. No shared image registry or GitHub runner is required.

Open [the dev page](http://gateway.localhost:8880/). Try shortening `https://example.com/`, open the short link and check its click count. If your browser cannot resolve the hostname, use a direct tunnel and open [the local page](http://127.0.0.1:8081/).

```bash
kubectl --context kind-gitops -n dev port-forward svc/frontend 8081:8080
```

## What happens to a link?

1. The browser reaches Traefik, the cluster's front door. Traefik sends the request to the frontend. Nginx serves the page and forwards requests under `/api/` and `/r/` to the API.
2. On `POST /api/shorten`, the API tries to read the page title through Squid, generates a random code and saves the code, URL and optional title in PostgreSQL.
3. On `GET /r/{code}`, the API reads the destination, tries to put the code on the Redis list called `clicks` and returns an HTTP 302 redirect. The browser visits the destination.
4. A worker takes codes from Redis and adds one to the matching database count. It tries to put a code back after a database failure. The count can lag, and a queue failure can lose a click even when the redirect works.
5. `GET /api/links/{code}` reads the saved details and count. PostgreSQL holds the lasting record. Redis has no persistent volume here.

## Everyday commands

Run from the config checkout. If setup downloaded tools, first run `export PATH="$PWD/.lab-tools:$PATH"` in a new terminal.

| Goal | Command |
| --- | --- |
| See which applications are synced and healthy | `kubectl --context kind-gitops -n argocd get applications` |
| Inspect dev | `kubectl --context kind-gitops -n dev get pods,svc,pvc` |
| Release a committed app change to dev | `bash scripts/deliver.sh dev` |
| Promote after review | `bash scripts/deliver.sh staging`, then `bash scripts/deliver.sh prod` |
| Test all environments, adding a sample link to each | `bash scripts/check-all.sh` |
| Compare running images to the registry | `python3 scripts/verify-local.py` |

If Docker or the cluster disappears, Git can describe the application again. It cannot recreate saved links or private keys. Read [operations and recovery](14-operations.md) before deleting anything. The [knowledge base index](README.md) includes the deeper exercises.
