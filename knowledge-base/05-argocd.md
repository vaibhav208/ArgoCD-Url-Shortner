# Argo CD

## What it is

A GitOps delivery tool that runs inside Kubernetes. It reads the desired state from Git, compares it with what is running, and makes the cluster match.

It does **not** build or test code, or push images. That is the pipeline's job.

## How it works

1. You create an `Application`: "take this folder in this repo and deploy it to this namespace in this cluster".
2. Argo CD renders the YAML (plain, Kustomize or Helm).
3. It compares the result with the live cluster.
4. A difference shows as **OutOfSync**.
5. A **sync** applies it, by hand or automatically.

By default it checks Git every few minutes. A webhook makes it react immediately.

## Components

| Component | Job |
|---|---|
| API server | Serves the UI, CLI and API; handles login and permissions |
| Repo server | Fetches Git and renders YAML |
| Application controller | Compares desired and live state, and syncs |
| Redis | Cache |
| Dex | Login through external providers (SSO) |
| ApplicationSet controller | Generates Applications |
| Notifications controller | Sends messages about events |

Argo CD's Redis is separate from the Redis in our app.

## Terms

### Basics
| Term | Meaning |
|---|---|
| Application | One deployment: source and destination |
| Source | Repo, revision and path (or chart) |
| Destination | Cluster and namespace |
| Project (AppProject) | Limits what a group of Applications may use: repos, destinations, object types |
| Target state | What Git says |
| Live state | What the cluster has |
| Refresh | Read Git again and compare |
| Sync | Make live match target |

### Status
| Term | Meaning |
|---|---|
| Synced / OutOfSync | Does live match Git? |
| Healthy | Working as expected |
| Progressing | Still rolling out |
| Degraded | Failed |
| Suspended | Paused, such as a paused canary |
| Missing | Should exist but does not |

Synced and Healthy are different. A crashing app can be Synced, because the cluster matches Git, and still Degraded.

### Sync behaviour
| Term | Meaning |
|---|---|
| Automated sync | Sync without anyone clicking |
| Prune | Delete objects that were removed from Git |
| Self-heal | Undo manual changes in the cluster |
| Sync options | Extra rules, such as `CreateNamespace=true` or `ServerSideApply=true` |
| Ignore differences | Fields to skip when comparing |
| Sync phase | PreSync, Sync, PostSync, SyncFail, plus deletion hooks |
| Sync wave | Number that orders objects; lower goes first |
| Hook | A task run in a phase, such as a migration before the new version |
| Sync window | Times when syncing is allowed or blocked |
| Finalizer | Decides whether deleting an Application also deletes its resources |
| Resource tracking | How Argo CD knows which objects belong to which Application |

### Scaling up
| Term | Meaning |
|---|---|
| App-of-apps | An Application that creates other Applications |
| ApplicationSet | A template plus a generator (list, Git folders, clusters) that creates many Applications |
| Multiple sources | One Application built from several repos or charts |
| Custom health check | Your own definition of healthy for a custom object |
| Config management plugin | Support for another YAML generator |

## The Argo family

| Tool | Purpose | In this project |
|---|---|---|
| Argo CD | GitOps delivery | Yes |
| Argo Rollouts | Canary and blue-green releases | Yes |
| Argo Workflows | Run multi-step jobs | No |
| Argo Events | Trigger actions from events | No |
