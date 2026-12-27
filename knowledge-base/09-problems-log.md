# Problems faced and how we fixed them

Only real problems go here, such as bugs, broken configuration and failed deployments. Small setup slips are left out.

Each entry: what happened, why, the fix, and what it teaches.

## kind could not import the image archive

The import ended with a missing content digest despite printing loading messages.
We separated registry images from local builds. Kubernetes pulls Redis and Postgres.
The image script builds the three local images with provenance disabled for this lab.
Check the exit status and verify tags with `docker exec gitops-worker crictl images`.

## Local Git server exited immediately

The Alpine Git image lacked git-daemon. The first Application URL contained an invalid IP
because the container had exited. The Git Dockerfile installs the daemon and local.sh
checks the address before applying the Application. Inspect `docker logs shortener-config-git`
and the Application conditions if fetching fails.

## HTTPS and Ingress health

An empty self-signed subject failed curl issuer checks. Adding short.localhost as the common name alongside its DNS SAN fixed verification. The NodePort Service had no load balancer address. Traefik now publishes the loopback address on Ingress and Argo CD reports Healthy. Test with bash scripts/routes.sh.

## Squid restarted on startup

Logs showed permission errors and the container termination reason was OOMKilled.
Run as UID 13 with writable log locations, a 1024 descriptor cap and 16 MB cache.
After the rollout, approved HTTPS succeeded, blocked requests returned 403 and
direct connections failed. Inspect /tmp/access.log inside the Squid container.

## Compose returned 502 on first startup

Nginx was reachable before FastAPI was ready. Compose now checks /readyz and
delays frontend startup until the API is healthy. A fresh isolated build passed.

## Two replicas landed on one node during rollout

Old Pods counted towards topology skew. Adding pod-template-hash to matchLabelKeys
separated revisions. All three namespaces ended with one API Pod per worker.

## Parallel checks collided on 8081

The test now asks kubectl for an available loopback port and passes it to Python.
All three smoke tests passed. The manual tunnel can still use 8081.

## Docker restarted with no kind nodes

Docker Desktop listed no containers or images. Existing volumes remained.
Use the encrypted controller backup and database snapshots for recovery.
The bootstrap now reads the GitHub repository directly. The local Git server
is an optional exercise. Restore before smoke testing because the smoke test
writes a link to each environment.

## A fresh Dex login returned to the sign-in screen

Dex accepted the student identity, but the API server tried to fetch the issuer
configuration through its own loopback interface on port 8090. Restarting the
API server after the Dex rollout loaded the provider configuration. The Chrome
test then saw only shortener-dev. The identity script now waits for both rollouts.

## A local image had two names

After switching from kind load to the local registry, containerd reported an
older import alias for the API. The Pod spec requested localhost:5001. The
runtime reported both names for the same content. scripts/verify-local.py
checks the requested reference, the actual Pod image ID and the registry
manifest and config digests. All three environments matched.
