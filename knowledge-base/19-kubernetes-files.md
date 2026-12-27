# Kubernetes files, settings and secrets

[Project summary](Summary.md) · [Argo CD walkthrough](18-argocd-flow.md) · [Squid walkthrough](20-squid.md)

This guide covers all 43 YAML files tracked in the config repository, the five YAML patches and both YAML files in the app repository. Some files are inputs to tools. For example, kind reads a cluster description, Helm reads values and templates, and Kustomize reads a list of resources. Applying every file directly with kubectl would skip those steps.

## Read one connection first

Open the frontend Service and Deployment in [base/frontend.yaml](../base/frontend.yaml). The Service has a selector for `app: frontend`. The Deployment puts that label on its Pods. When a Pod is ready, the Service gives other components a stable way to reach it even if the Pod is replaced. The file name itself has no effect on routing.

```text
Browser --> kind host port --> Traefik --> frontend:8080 (Nginx)
                                              |
                                         api:8000
                                         /   |   \
                               db:5432  redis:6379  squid:3128 --> allowed title sites
                                  ^          |
                                  |          v
                                  +------- worker
```

The worker pulls messages from Redis. It needs no inbound Service. Names such as db resolve inside the caller's namespace, so dev's worker connects to dev's database. A name like `receiver.release-lab.svc` explicitly points to another namespace.

In YAML, `kind` tells Kubernetes what to create, `metadata.name` names it and `spec` describes the desired behavior. A line of three dashes starts another document. One file can therefore create a Service and a Deployment together. A container image supplies the program. Environment variables and mounted files supply its settings.

## 1. Create the machines and entry points

| File | Who reads it and what it connects |
| --- | --- |
| [cluster/kind-config.yaml](../cluster/kind-config.yaml) | setup.sh creates one control plane and two workers. It binds host loopback ports 8880 and 8443 to node ports 30080 and 30443 on the control plane. |
| [cluster/rebuild.yaml](../cluster/rebuild.yaml) | rebuild.sh uses this separate three-node recovery cluster. It maps 18880 and 18443 to the same node ports so both clusters can run together. |
| [platform/traffic/values.yaml](../platform/traffic/values.yaml) | traffic.sh passes this to the Traefik Helm chart. It opens the two NodePorts, enables Ingress and Gateway support and lets routes in other namespaces use the lab Gateway's web listener. |
| [overlays/dev/routes.yaml](../overlays/dev/routes.yaml) | A self-signed Issuer named lab signs Certificate shortener. cert-manager puts its key and certificate in Secret shortener-tls. The Ingress uses it for short.localhost. A separate HTTPRoute for gateway.localhost attaches to Gateway lab in traefik. Both send traffic to frontend port 8080. |

Try http://gateway.localhost:8880/ or https://short.localhost:8443/. The HTTPS certificate is local and self-signed. Staging and prod have no equivalent route in their overlays. To test staging directly, run `kubectl --context kind-gitops -n staging port-forward svc/frontend 8082:8080` and open http://127.0.0.1:8082/.

## 2. Tell Argo CD what to manage

| File | Role |
| --- | --- |
| [bootstrap/root.yaml](../bootstrap/root.yaml) | Defines shortener-root. Its two sources read the fleet chart and the external values file from main. The local Git script replaces the repository URLs at apply time. |
| [bootstrap/environments.yaml](../bootstrap/environments.yaml) | Supplies the list staging and prod. Dev has its own template. |
| [fleet/Chart.yaml](../fleet/Chart.yaml) | Identifies the fleet Helm chart and its version. The chart version is separate from the application image tag. |
| [fleet/values.yaml](../fleet/values.yaml) | Default Git repository address. The root passes the active address into the chart as repo. |
| [fleet/templates/project.yaml](../fleet/templates/project.yaml) | Creates AppProject shortener before the children. Limits Git source and destination namespaces, permits Namespace as a cluster-wide resource, defines a reader role and warns about orphan resources with TLS and Istio exceptions. Sets the Sunday prod sync window. |
| [fleet/templates/dev.yaml](../fleet/templates/dev.yaml) | Creates shortener-dev from overlays/dev. Creates the namespace with baseline Pod Security enforcement, enables pruning and self-healing and leaves API replica count to the autoscaler. |
| [fleet/templates/set.yaml](../fleet/templates/set.yaml) | Creates the ApplicationSet that repeats those rules for staging and prod. preserveResourcesOnDeletion protects workloads when generated Applications are deleted. Normal sync pruning still applies. |

## 3. Assemble the shared application

| File | Objects and connections |
| --- | --- |
| [base/kustomization.yaml](../base/kustomization.yaml) | Lists the other base resources. Generates ConfigMaps queue from a literal setting and squid from [base/squid.conf](../base/squid.conf). Kustomize adds content hashes to generated names and updates references to match. |
| [base/frontend.yaml](../base/frontend.yaml) | Service and Deployment frontend. An init container runs nginx -t before startup. A continuing sidecar checks the local page every 30 seconds. Nginx serves the UI and forwards /api/ and /r/ to api:8000 using the app repo's frontend/nginx.conf. |
| [base/api.yaml](../base/api.yaml) | Service and Deployment api. The API receives requests on 8000, reads the connection Secret and queue ConfigMap, and uses explicit proxy settings. The readiness probe checks /readyz, including a query against links. The liveness probe checks /healthz. Readiness controls traffic. Repeated liveness failures cause a restart. |
| [base/db.yaml](../base/db.yaml) | A headless Service named db returns Pod addresses. A one-replica StatefulSet gives PostgreSQL a stable Pod name db-0 and its own 1 GiB claim data-db-0 mounted at /var/lib/postgresql. It reads Secret postgres and checks readiness with pg_isready. |
| [base/migrate.yaml](../base/migrate.yaml) | A wave 1 Sync hook Job runs python migrate.py from the API image with Secret connection. It creates links if missing, with code as primary key, URL, optional title, click count and creation time. The wave 2 app workloads follow. |
| [base/redis.yaml](../base/redis.yaml) | Service and single-replica Redis Deployment on 6379. redis-cli ping checks availability. Pending click events can be lost if the Pod is replaced. |
| [base/worker.yaml](../base/worker.yaml) | A Deployment with one worker reads queue and connection. It takes a code from the clicks list and updates PostgreSQL. No web port is needed. |
| [base/proxy.yaml](../base/proxy.yaml) | Service and Deployment squid. Mounts the generated squid ConfigMap under /config and starts Squid with /config/squid.conf. |
| [base/network.yaml](../base/network.yaml) | Two NetworkPolicies select API and Squid Pods. API ingress comes from frontend on 8000. API egress goes to DNS, db, redis and squid. Squid ingress comes from API on 3128. See the [request examples](20-squid.md). |
| [base/backup.yaml](../base/backup.yaml) | A 1 GiB backups claim, prepare-backups Job and backup CronJob. The Job triggers storage binding and checks writability. Daily at 02:15 India time the CronJob runs pg_dump, checks the archive listing for links data, then renames the temporary dump. It prevents overlaps and removes dumps older than six whole days using find -mtime +6. The claim has Prune=false. |

A backup on the same cluster can disappear with the cluster. The archive listing check does not prove a restore will work. See [recovery exercises](14-operations.md) for separate restore tests.

## 4. Set limits and collect signals

| File | What it controls |
| --- | --- |
| [base/security.yaml](../base/security.yaml) | ServiceAccount shortener disables automatic API token mounting. The observer Role and RoleBinding let the shortener-observers group get, list and watch Pods, Services and events. The API disruption budget allows at most one unavailable replica during voluntary disruptions such as a drain. |
| [base/quota.yaml](../base/quota.yaml) | ResourceQuota budget caps each namespace at 24 Pods, four volume claims and 5 GiB of requested storage. |
| [base/capacity.yaml](../base/capacity.yaml) | LimitRange supplies missing per-container requests of 25m CPU and 32Mi memory and limits of 500m and 256Mi. The wave 3 HorizontalPodAutoscaler targets 70% average CPU utilization relative to requests and keeps two to three API replicas. |
| [platform/metrics/kustomization.yaml](../platform/metrics/kustomization.yaml) | Imports Metrics Server v0.8.0 and adds --kubelet-insecure-tls for the lab. This skips kubelet certificate verification. Metrics Server supplies the CPU data used by the autoscaler. |
| [platform/security/priority.yaml](../platform/security/priority.yaml) | Creates the cluster-wide shortener-api PriorityClass with value 100. The API also prefers gitops-worker, tolerates the lab=shortener PreferNoSchedule taint and spreads replicas across eligible hostnames. |
| [platform/logs/daemonset.yaml](../platform/logs/daemonset.yaml) | Starts a log reader on eligible nodes in lab-logs. It mounts /var/log/pods read-only and follows dev worker logs. The Redis image here provides command-line tools. It does not run the queue. |

A CPU request of 50m means 0.05 of a CPU core. Requests help Kubernetes decide where a Pod fits. Limits restrict what it can use. Explicit values in a container take precedence over defaults.

## 5. Choose the environment

The three overlays reuse the same base. Each row names every file in that environment folder.

| Environment | Assembly and version | Database initialization | Client connection |
| --- | --- | --- | --- |
| dev | [overlays/dev/kustomization.yaml](../overlays/dev/kustomization.yaml) includes routes as well as the base | [overlays/dev/postgres.yaml](../overlays/dev/postgres.yaml) | [overlays/dev/connection.yaml](../overlays/dev/connection.yaml) |
| staging | [overlays/staging/kustomization.yaml](../overlays/staging/kustomization.yaml) selects staging | [overlays/staging/postgres.yaml](../overlays/staging/postgres.yaml) | [overlays/staging/connection.yaml](../overlays/staging/connection.yaml) |
| prod | [overlays/prod/kustomization.yaml](../overlays/prod/kustomization.yaml) selects prod | [overlays/prod/postgres.yaml](../overlays/prod/postgres.yaml) | [overlays/prod/connection.yaml](../overlays/prod/connection.yaml) |

Each kustomization replaces the three shortener image names with localhost:5001/shortener names and supplies a full app commit as newTag. The migration uses the same image as the API. The frontend checks use the frontend image. The local registry script configures containerd on each kind node so its localhost:5001 pulls go to shortener-registry:5000 on Docker's kind network. Image layers live in the shortener-images Docker volume.

### Where each value comes from

| Value | Stored or generated where | Used by |
| --- | --- | --- |
| POSTGRES_USER, POSTGRES_DB, POSTGRES_PASSWORD | Each postgres.yaml holds encrypted values. Fresh setup uses app, shortener and a separate random password for each environment. | PostgreSQL initialization and backup. The backup process sets PGPASSWORD inside its shell. |
| DATABASE_URL | Each connection.yaml holds one encrypted connection string containing the same password and the address db:5432. | API, worker and migration Job |
| REDIS_URL | The queue ConfigMap generated from the shared base contains redis://redis:6379/0. | API and worker |
| CLICK_QUEUE | The string clicks is defined in both api/main.py and worker/worker.py. | Producers and consumers must agree on the list name. |
| HTTP_PROXY and HTTPS_PROXY | Plain env entries in the API Deployment, both set to http://squid:3128. | Python HTTPX during title lookup |
| Allowed hosts and ports | [base/squid.conf](../base/squid.conf) becomes a mounted ConfigMap file. | Squid |
| repo, environments, newName and newTag | Helm values, root parameters and Kustomize overlays in Git. | Argo CD rendering and image selection |
| CONTEXT, KIND_CLUSTER and GIT_SOURCE | setup.sh exports kind-gitops, gitops and local for its child scripts. | Host tools. These are separate from Pod environment variables. |

### Follow a database password from setup to a Pod

1. [init-secrets.py](../scripts/init-secrets.py) checks the cluster certificate and validates both encrypted files for each namespace. Valid credentials are reused. If they fail validation and existing database state is detected, initialization stops.
2. For an empty environment needing credentials, Python generates a random password. The seal helper in [rotate.py](../scripts/rotate.py) sends the values to kubeseal through standard input. Only encrypted SealedSecret manifests are written to the overlay and committed locally. Each is bound to its name and namespace.
3. Argo CD applies the SealedSecret. The controller in kube-system uses its private key to create an ordinary Kubernetes Secret with the matching name in the destination namespace. Copying ciphertext to a differently named namespace or an unrelated cluster generally fails.
4. At container startup, envFrom imports keys from a Secret or ConfigMap as environment variables. A running process keeps its original environment. Updating a Secret alone does not reload it or change an existing PostgreSQL user's password.
5. Rotation must coordinate the database account, both encrypted files and affected processes. The rotation exercise expects a recovery cluster too. Read the script before using it. For lost keys with existing data, follow [recovery](15-rebuild.md) before attempting a new install.

A Kubernetes Secret's base64 representation is reversible. Anyone with permission to read it can recover its values. Keep private keys, passwords, dumps, decrypted files and terminal output containing them out of Git. The optional recovery files in ../.lab-backup include keys.enc and student.enc. The macOS recovery path also requires the original Keychain item. A new installation does not supply a backup of another machine's keys.

For a check that prints names and status without printing password values, run these commands.

```bash
kubectl --context kind-gitops -n dev get sealedsecrets
kubectl --context kind-gitops -n dev get secret postgres connection -o name
kubectl --context kind-gitops -n dev get configmaps,pvc
kubectl kustomize overlays/dev | grep '^kind:'
```

## 6. Argo CD extensions and login

| File | How it connects |
| --- | --- |
| [bootstrap/revision.yaml](../bootstrap/revision.yaml) | revision-demo watches experiments/plugin on main. It selects the revision plugin, targets release-lab and subscribes to lab-ready notifications. |
| [platform/argocd/plugin.yaml](../platform/argocd/plugin.yaml) | ConfigMap revision-plugin holds a plugin definition. It takes ARGOCD_APP_REVISION from Argo CD and prints a build-info ConfigMap containing that Git revision. |
| [platform/argocd/repo.patch](../platform/argocd/repo.patch) | Adds the plugin sidecar and mounts its config into the Argo CD repository server. |
| [platform/argocd/health.patch](../platform/argocd/health.patch) | Teaches Argo CD to show a SealedSecret as progressing, healthy or degraded according to the controller's Synced condition. |
| [platform/argocd/notifications.patch](../platform/argocd/notifications.patch) | Defines a webhook, message and trigger. For a subscribed app it sends the app name and revision once per synced revision. |
| [platform/argocd/receiver.yaml](../platform/argocd/receiver.yaml) | Service and Deployment receiver listen on 8080 in release-lab. The webhook uses receiver.release-lab.svc. |
| [platform/identity/dex.patch](../platform/identity/dex.patch) | Optional Dex login for student@lab.invalid. The password hash reference resolves to dex.student.hash in argocd-secret. The identity script sets that hash. |
| [platform/identity/rbac.patch](../platform/identity/rbac.patch) | Optional Argo CD permissions let the student view the project, dev Application and its logs. These are separate from the Kubernetes observer Role. |

The admin initial password belongs to argocd-initial-admin-secret in argocd. The dev HTTPS key belongs to shortener-tls in dev. Neither is the database password. The local registry uses no login and is intended for a trusted local Docker network.

## 7. Optional experiments and other YAML

| File | Purpose |
| --- | --- |
| [experiments/mesh/lab.yaml](../experiments/mesh/lab.yaml) | Istio PeerAuthentication requires mutual TLS. An echo Service and Deployment plus client and plaintext Pods demonstrate the difference between mesh and plain traffic. |
| [experiments/releases/blue-green.yaml](../experiments/releases/blue-green.yaml) | Argo Rollouts keeps active and preview Services for the colors Rollout. Promotion is manual so the preview can be checked first. |
| [experiments/releases/canary.yaml](../experiments/releases/canary.yaml) | The canary Rollout sets a 50% step. Its AnalysisTemplate asks Prometheus for the candidate error ratio and requires a single result below 5%. STATUS controls the demo response. |
| [.github/workflows/promote.yaml](../.github/workflows/promote.yaml) | Manually triggered GitHub workflow to propose a staging or prod change through a pull request. Local delivery runs independently. |
| [App compose.yaml](https://github.com/vaibhav208/url-shortener/blob/main/compose.yaml) | Docker Compose test stack on the host. publish-local.sh creates a temporary override for the exact images and a temporary browser port. |
| [App .github/workflows/images.yaml](https://github.com/vaibhav208/url-shortener/blob/main/.github/workflows/images.yaml) | Optional manual GitHub workflow for testing and publishing ARM64 images. The local setup uses Docker on your computer. |

The repository also references external installation manifests and charts. [setup.sh](../scripts/setup.sh) installs Argo CD, [bootstrap.sh](../scripts/bootstrap.sh) installs Sealed Secrets, [traffic.sh](../scripts/traffic.sh) adds Gateway API definitions, Traefik and cert-manager, and [operations.sh](../scripts/operations.sh) installs Prometheus and Argo Rollouts. Those downloads explain why the running cluster contains many more objects than the files listed here.
