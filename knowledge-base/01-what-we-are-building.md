# What we are building

## The product

A URL shortener. You paste a long link, get a short one, and see how many times it was clicked. When a link is shortened, the API also fetches the page title.

The app is deliberately small. The real subject is **how it is run and delivered**.

## The parts and why each one exists

| Part | What it does | What it lets you learn |
|---|---|---|
| Frontend (Nginx) | Serves the web page and forwards `/api` to the API | Reverse proxy, ConfigMap, Deployment, Service |
| API | Creates short links, redirects, returns click counts, fetches titles | Probes, config, secrets, autoscaling, canary releases |
| Worker | Counts clicks in the background | A workload with no incoming traffic, queues, scaling |
| Redis | Holds the queue of click events | Internal-only Service |
| PostgreSQL | Stores links and counts | StatefulSet, persistent storage, migrations, backups |
| Squid (egress proxy) | The only way out to the internet | NetworkPolicy, SSRF protection |
| Traefik | Lets traffic into the cluster | Ingress, Gateway API |

## Three environments

The same app runs as **dev**, **staging** and **prod**. They differ only in settings (replica count, resource limits, hostnames, image version). On your machine they are namespaces in one local cluster.

## Two Git repositories

| Repository | Holds | Who changes it |
|---|---|---|
| App repo | Source code, Dockerfiles, CI workflow | You |
| Config repo | Kubernetes YAML (Kustomize) | You, and the CI pipeline (image tag) |

**Why two?** Code and deployment change for different reasons and need different permissions. It also stops the pipeline's own commit from triggering the pipeline again.

## Done when

- A code change reaches dev without any manual `kubectl`.
- Production changes only through a reviewed pull request.
- The API can reach the internet only through the egress proxy.
- A bad canary release is stopped automatically.
- The setup can be rebuilt from Git on a new cluster (database data and the Sealed Secrets key need separate backups).
