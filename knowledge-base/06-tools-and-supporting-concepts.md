# Other tools and concepts

## Tools

| Tool | What it is | Why we use it |
|---|---|---|
| Python | Programming language | API and worker |
| FastAPI | Python web framework | Short, readable API code |
| Uvicorn | Server that runs FastAPI apps | Runs the API in its container |
| Docker | Builds and runs containers | Package each part of the app |
| Docker Compose | Runs several containers from one file | Check the app works before Kubernetes |
| kind | Kubernetes inside Docker containers | Free local multi-node cluster |
| kubectl | Kubernetes command line | Inspect and troubleshoot |
| Kustomize | Base YAML plus per-environment changes, no templates | dev, staging, prod without copying files |
| Helm | Package manager using templated charts | Installing third-party software; comparing with Kustomize |
| Git and GitHub | Version control and hosting | The source of truth |
| Local Bash scripts | Delivery pipeline | Test, build, push |
| Local registry on port 5001 | Stores images | Cluster pulls from here |
| Traefik | Ingress and Gateway controller | Traffic into the cluster |
| Nginx | Web server and reverse proxy | Frontend |
| Squid | Forward proxy | Controlled traffic out of the cluster |
| Redis | In-memory data store | Click queue |
| PostgreSQL | Relational database | Permanent data |
| Sealed Secrets | Encrypts secrets so they can live in Git | Only the cluster can decrypt them |
| Metrics Server | Basic resource metrics | HPA and `kubectl top` |
| Prometheus | Collects and queries metrics | Judge whether a canary is healthy |
| Argo Rollouts | Advanced release strategies | Canary and blue-green |
| Istio or Linkerd | Service mesh | Optional, later |

## Concepts

| Term | Meaning |
|---|---|
| Image | Packaged application and its dependencies |
| Container | A running image |
| Tag / digest | Movable name / fixed fingerprint of an image |
| Multi-stage build | Build in one image, ship a smaller one |
| Reverse proxy | Sits in front of servers and receives requests for them |
| Forward proxy | Sits in front of clients and makes requests for them |
| CI | Automatically test and build every change |
| CD | Automatically deliver it |
| Rolling update | Replace Pods gradually |
| Blue-green | Run old and new side by side, then switch |
| Canary | Send a small share of traffic to the new version first |
| Database migration | Versioned change to the database structure |
| TLS | Encryption for HTTPS |
| Observability | Metrics, logs and traces |
