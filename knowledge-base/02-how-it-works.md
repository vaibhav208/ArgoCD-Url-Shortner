# How things work

## Architecture

```
Browser
   |
Traefik (Ingress / Gateway)
   |
Frontend (Nginx) --/api--> API ----> Redis ----> Worker
                            |                      |
                            +----> PostgreSQL <----+
                            |
                            +----> Squid ----> websites
```

## What happens at runtime

The exact URL paths are decided when we write the API.

**Shortening a link**
1. The browser sends the long URL to Nginx on `/api`.
2. Nginx forwards it to the API.
3. The API asks Squid to fetch the page, and reads its title.
4. The API saves the short code, URL and title in PostgreSQL.
5. The short link goes back to the browser.

**Clicking a short link**
1. The request reaches the API.
2. The API looks up the long URL in PostgreSQL.
3. It drops a "clicked" event into Redis and redirects you immediately.
4. The worker takes the event from Redis and increases the count in PostgreSQL.

**Why a queue?** The redirect stays fast, and clicks wait in Redis if the worker is briefly down.

**Why a proxy for titles?** The API fetches URLs that strangers type in. Without a guard, someone could ask it to fetch an internal address such as the database or a cloud metadata endpoint. This attack is called **SSRF** (server-side request forgery). Squid blocks private addresses, and NetworkPolicy stops the API from going around Squid.

## How a change gets deployed

```
git commit (app repo)
   |
scripts/deliver.sh dev -> build -> test -> publish to localhost:5001
   |
Pipeline writes the new image tag into the config repo (dev)
   |
Argo CD notices Git differs from the cluster
   |
Argo CD applies the change; Kubernetes does a rolling update
```

Promotion to staging and prod is a **local overlay commit** that reuses the same image. You build once and deploy that exact image everywhere, so what you tested is what you release.

## Push and pull deployment

| | Push (classic CI/CD) | Pull (GitOps) |
|---|---|---|
| Who deploys | The pipeline runs `kubectl apply` | An agent inside the cluster fetches from Git |
| Cluster credentials | Stored in the CI system | Stay in the cluster |
| Manual changes | Go unnoticed | Detected, and can be reverted |
| Rollback | Re-run an old pipeline | `git revert` |

## GitOps in four ideas

1. **Declarative:** you describe the result you want, not the steps.
2. **Versioned:** that description lives in Git, with history.
3. **Pulled automatically:** an agent applies it.
4. **Continuously reconciled:** the agent keeps comparing and correcting.
