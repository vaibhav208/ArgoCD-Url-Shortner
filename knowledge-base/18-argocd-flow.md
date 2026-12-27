# How Argo CD deploys this project

[Project summary](Summary.md) · [File guide](19-kubernetes-files.md) · [Squid](20-squid.md)

**GitOps** means we write down what should run in Git. Argo CD reads that description, compares it with Kubernetes and applies the changes. Kubernetes then starts the containers. The build and test work happens in scripts on the developer's machine.

## Follow the two paths

```text
App Git commit --> build and test --> local Docker registry
                                              |
                                  nodes pull image by tag
                                              v
Config Git commit --> Argo CD --> Kubernetes Deployments --> Pods
        ^                             |
        |                             +-- report health to Argo CD
        +-- overlay records the app commit as the image tag
```

There are two different commit IDs. The **app commit** identifies the source used for the images. The **config commit** identifies the deployment instructions that Argo CD read. A documentation commit can advance the second without changing any image. You can compare them from the config directory.

```bash
git -C ../url-shortener rev-parse HEAD
git rev-parse main
grep newTag overlays/dev/kustomization.yaml
kubectl --context kind-gitops -n argocd get app shortener-dev -o jsonpath='{.status.sync.revision}{"\n"}'
```

## What starts first?

1. [setup.sh](../scripts/setup.sh) checks the tools and repositories. It starts or creates the gitops cluster and installs Argo CD in the argocd namespace if missing.
2. [bootstrap.sh](../scripts/bootstrap.sh) installs the Sealed Secrets controller, prepares credentials, and sets up metrics, scheduling priority, logs, Traefik and certificates. These platform changes are made by scripts. The root application does not continuously repair them.
3. Setup loads dev-v1 images for exercises. For the real application it reads the versions already pinned in the overlays. It tests and publishes each distinct version to the local registry. Running setup again does not automatically promote the newest app code.
4. [local.sh](../scripts/local.sh) starts shortener-config-git. It mounts this checkout's .git directory read-only and serves committed history on the kind Docker network. It substitutes the container address for the GitHub URL while applying the root manifest. The checked-in file keeps its original URL.
5. Argo CD can now read `git://<container-IP>/config.git`. Its repository server renders YAML. Its application controller compares those resources with the live cluster and requests changes. The ApplicationSet controller generates the staging and prod Applications.
6. Setup adds Prometheus, Argo Rollouts and the revision demonstration. It waits for deployments and runs application, network, route and image checks. The release experiments and optional identity lab have separate instructions.

## How one root creates three environments

```text
shortener-root  (Argo CD Application in the default project)
  |-- fleet Helm chart + bootstrap/environments.yaml
  |-- shortener AppProject       permissions and allowed destinations
  |-- shortener-dev Application  --> overlays/dev     --> dev
  +-- shortener ApplicationSet
        |-- shortener-staging    --> overlays/staging --> staging
        +-- shortener-prod       --> overlays/prod    --> prod
```

The root reads the same repository twice. One source points at the Helm chart. The other gives the chart a reference named `values` so it can read the environment list outside the chart directory. Helm fills in the templates. Dev is written separately. For each item in the list the ApplicationSet creates a child Application. Adding another environment also requires project permission, an overlay and changes to scripts that loop over three names.

Each child runs **Kustomize**, which combines the shared base with one environment's namespace, credentials and image choices. Dev also adds browser routes. The Kubernetes objects land in the target namespace. The Argo CD Application objects stay in argocd.

### Order inside a sync

Argo CD groups resources by a number called a sync wave. Lower numbers go first. The project is created in wave -1 of the root sync. In each child a separate sequence starts.

| Wave | Work | Why the next step waits |
| --- | --- | --- |
| 0, the default | Services, storage, credentials, PostgreSQL, Redis, Squid and other unnumbered resources | Later work needs the database and settings |
| 1 | The migrate Sync hook runs Python from the API image | The links table must exist before the API becomes ready |
| 2 | API, worker and frontend Deployments | The application can now serve requests |
| 3 | API autoscaler | It needs a Deployment to scale |

A successful migration Job is deleted. Before the next hook run, Argo CD removes the previous hook if it remains. A failed migration can block later waves. Inspect its logs before retrying.

## Release a home page change

Commit the change in the app repo. Then run each command from the config repo after checking the previous result.

```bash
bash scripts/deliver.sh dev
bash scripts/deliver.sh staging
bash scripts/deliver.sh prod
```

- **Dev.** The script checks that Argo CD is reading local Git. It exports the app commit with git archive, builds or reuses API, worker and frontend images, and starts an isolated Compose test on a temporary port. A passing test allows publication to localhost:5001. The dev overlay gets the three full commit tags.
- **Staging and prod.** Each command checks the previous environment and copies only its images block. Passwords, routes, databases and namespaces stay separate. A promotion reuses the tested build.
- **Every stage.** Kubernetes validates the rendered overlay with a server-side dry run. If the overlay changed, the script commits just that file locally. It requests a refresh, waits for the expected config revision to be Synced and Healthy, exercises a redirect and worker update, then compares image content with the registry.

The choice to promote is manual. Reconciliation after the commit is automatic. A push to GitHub alone does not update another developer's local main branch, cluster or registry. Shared base changes can reach **all three** environments as soon as they are committed to local main. The separate promotion steps apply to image choices.

## Read the dashboard

```bash
kubectl --context kind-gitops -n argocd port-forward svc/argocd-server 8090:443
```

Keep the tunnel open. Visit [Argo CD](https://localhost:8090). The local certificate may trigger a browser warning. For the initial admin login, retrieve the password privately from the argocd-initial-admin-secret Secret. A changed password may differ from the initial one.

| What you see | Meaning and first check |
| --- | --- |
| Synced | Live resources match the rendered Git revision. Check health separately. |
| OutOfSync | Compare the app diff and source revision. The project blocks automatic prod sync on Sundays from 03:00 to 03:15 India time. Manual sync is allowed then. |
| Progressing or Degraded | Inspect Pods, events and migration logs in the destination namespace. |
| Comparison error | Check whether the Git container is reachable and the overlay renders. Run `bash scripts/local.sh` to refresh the local Git address after an IP change. |
| ImagePullBackOff | Check the registry, tag and node mapping. See [local delivery](16-local-delivery.md). |

Self-healing repairs manual edits to managed resources. Pruning removes managed resources dropped from Git, subject to exceptions such as the backups claim. The API replica count is ignored so the autoscaler can change it. For rollback, revert the relevant overlay commit on local main and check that the old images still exist. Reverting an image does not undo a database migration.
