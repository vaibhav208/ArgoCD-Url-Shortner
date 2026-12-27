# Why the URL shortener uses Squid

[Project summary](Summary.md) · [Argo CD walkthrough](18-argocd-flow.md) · [Kubernetes file guide](19-kubernetes-files.md)

**Squid controls which websites the API can contact when it tries to read a page title.** You can still save a link to a site outside the allowed list and follow it in your own browser.

## Why does the server visit a URL at all?

When you submit `https://example.com/`, the API tries to find the HTML title, “Example Domain”, so the saved link can have a useful label. That small feature means a user can influence where a program inside the cluster sends a request.

A server inside Kubernetes can reach services that a visitor's browser cannot reach. Letting users make a server fetch arbitrary destinations is a risk called **server-side request forgery**, or SSRF. In this lab we want a very short list of approved destinations and a way to show that other title requests are blocked.

## Why choose Squid?

- It understands HTTP destinations, ports and the CONNECT method used for HTTPS tunnels. We can express the rules in a small text file.
- Python's HTTPX library already reads proxy environment variables. The application developer can keep the title parser simple while the cluster configuration defines the allowed sites.
- Kubernetes NetworkPolicy controls which Pods and ports the API may reach. Squid can then decide which website names are acceptable. Both checks matter.
- The rules are visible in Git and testable from a running API Pod. This is useful for a learning lab. The trade-off is an extra service to run, a possible delay and one more place where a title lookup can fail.

Squid is often used for caching. This project explicitly disables caching with `cache deny all`. Its job here is controlling outgoing requests.

## Three different routes

```text
1. Submit the link
   browser --> Traefik --> Nginx --> API --> PostgreSQL

2. Look up a title during submission
   API --> squid:3128 --> approved website --> title returned to API

3. Follow a saved link
   browser --> Nginx via Traefik --> API --> HTTP 302 back to browser
   browser --> destination website
```

Traefik and Nginx are **reverse proxies**. They accept incoming requests on behalf of services. Squid is a **forward proxy**. It accepts an outgoing request on behalf of the API. The visitor's browser follows the final redirect directly. Squid does not check that visit, scan the saved URL for malicious content or guarantee the destination is safe.

## Follow one title request

1. The app's [api/main.py](https://github.com/vaibhav208/url-shortener/blob/main/api/main.py) calls [fetch_title](https://github.com/vaibhav208/url-shortener/blob/main/api/title.py) before it saves the link.
2. [base/api.yaml](../base/api.yaml) sets both HTTP_PROXY and HTTPS_PROXY to `http://squid:3128`. The address describes how to contact the proxy. For HTTPS, the client asks Squid to open a tunnel to the destination on port 443. The client then negotiates TLS through that tunnel. This configuration does not decrypt the site's HTTPS content.
3. Kubernetes DNS resolves squid to the Service in the same namespace. [base/proxy.yaml](../base/proxy.yaml) selects Pods labelled app=squid. Squid starts with the rules mounted at /config/squid.conf.
4. Squid checks the request against its rules in order. For an allowed destination it opens the connection. A denied request may produce an HTTP 403 or a proxy connection error, depending on whether the request uses a tunnel.
5. HTTPX follows redirects. A new destination must pass proxy checks too. The title code looks for HTML, parses up to 200,000 bytes and returns at most 200 title characters. It uses a three-second HTTPX timeout and checks elapsed time while reading chunks. The five-second check is not a strict total deadline.
6. If no usable title is found, the API can still store the URL and return a short code. The parser does not check HTTP success status, so an HTTP error page with a title can sometimes supply its own title.

## Read the rules in order

Open [base/squid.conf](../base/squid.conf). An ACL is a named test. A line starting with http_access uses those tests to allow or deny a request. The first matching access rule decides.

| Step | Rule in plain words | Example |
| --- | --- | --- |
| 1 | Reject destination ports other than 80 and 443. | A web request to db on port 5432 is denied. |
| 2 | Allow CONNECT tunnels only on 443. | A CONNECT request to port 80 is denied. |
| 3 | Require one of the two named hosts, example.com or www.example.com. | example.org and an arbitrary subdomain are denied. |
| 4 | Reject addresses in the listed internal or special ranges. | An allowed name resolving to a listed private address is denied. |
| 5 | Permit a listed site that passed the earlier rules. | A normal public https://example.com/ lookup can succeed. |
| 6 | Deny anything left over. | An unmatched request has no default permission. |

The address list includes loopback, private IPv4 networks, link-local addresses and several IPv6 ranges. It is a specific list in the file. Treat it as a lab policy with limited coverage. The host allowlist is intentionally small.

## What stops the API from skipping Squid?

[base/network.yaml](../base/network.yaml) contains two policies. They rely on a networking implementation that enforces Kubernetes NetworkPolicy.

| Selected Pods | Permitted connections under these rules |
| --- | --- |
| API, incoming | frontend on TCP 8000 |
| API, outgoing | Cluster DNS on TCP and UDP 53, db on 5432, redis on 6379 and squid on 3128 |
| Squid, incoming | API Pods in the same namespace on TCP 3128 |

Database and Redis clients use their normal protocols directly. Squid handles the web lookup. The proxy policy limits incoming traffic to Squid. Its outgoing website restrictions come from squid.conf. These policies do not isolate every Pod in the namespace. Additional NetworkPolicies can also grant access.

## Test it yourself

Run the existing [egress test](../scripts/egress.sh) from the config repository.

```bash
bash scripts/egress.sh dev
```

The test executes Python inside a running API Pod. It expects the approved HTTPS lookup to return Example Domain. It expects HTTP 403 for both the database web request and example.org. Finally it disables HTTPX's environment proxy settings for one direct request and expects a connection error or timeout. A successful direct connection fails the test.

| Symptom | First check |
| --- | --- |
| Links work but example.com has no title | Check Squid readiness, DNS and internet access. Verify both proxy variables in the API manifest. |
| A blocked website still redirects | Expected. The browser follows the saved URL independently. |
| A direct API request reaches the internet | Review network policy enforcement, Pod labels and other policies granting egress. |
| New rules do not appear | Check local main, Argo CD sync status and the generated ConfigMap name in the Squid Deployment. |

```bash
kubectl --context kind-gitops -n dev get pods -l app=squid
kubectl --context kind-gitops -n dev get svc squid
kubectl --context kind-gitops -n dev get networkpolicy
kubectl --context kind-gitops -n dev logs deployment/squid --tail=30
kubectl --context kind-gitops -n dev exec deployment/squid -- tail -n 10 /tmp/access.log
```

Access logs can contain request details. Keep them private. If the access log has no entries yet, make a test request first.

## Where to change the policy

Edit the sites ACL in [base/squid.conf](../base/squid.conf). Review any new domain and redirects carefully. [base/kustomization.yaml](../base/kustomization.yaml) creates a ConfigMap whose name changes with its contents. Kustomize updates the Deployment's volume reference, so a sync rolls out Pods using the new file. A shared base edit affects all three environments. Review the rendered overlays before committing and update the tests if the intended results change.
