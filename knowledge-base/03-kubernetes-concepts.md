# Kubernetes topics: meaning and use

Kubernetes runs containers across machines. You declare the **desired state**, and **controllers** keep working to make the actual state match it.

## Cluster architecture

| Term | Meaning |
|---|---|
| Cluster | A set of machines managed as one |
| Node | One machine (here, a Docker container made by kind) |
| Control plane | The part that makes decisions |
| Worker node | Runs your application Pods |
| kube-apiserver | The front door; everything talks to it |
| etcd | Database holding all cluster state |
| kube-scheduler | Picks a node for each new Pod |
| kube-controller-manager | Runs the loops that keep desired state true |
| kubelet | Agent on each node that runs Pods |
| Container runtime | Actually runs containers (containerd) |
| kube-proxy | Sets up Service networking on each node |
| CNI plugin | Gives Pods their network |
| CoreDNS | Name lookup inside the cluster |

## Workloads

| Object | Meaning | Our use |
|---|---|---|
| Pod | Smallest unit: one or more containers sharing network and storage | Everything runs in one |
| ReplicaSet | Keeps N copies of a Pod | Created by Deployments |
| Deployment | Manages ReplicaSets, rolling updates, rollback | Frontend, API, worker, Squid |
| StatefulSet | Pods with stable names and their own storage | PostgreSQL |
| DaemonSet | One Pod on each node | Log collector |
| Job | Runs until it finishes | Database migration |
| CronJob | Job on a schedule | Backups |
| Init container | Runs before the main container | Wait for a dependency |
| Sidecar | Helper container beside the main one | Service mesh (optional) |

## Organising

| Term | Meaning |
|---|---|
| Namespace | A named partition: dev, staging, prod, argocd |
| Label | Key-value tag on an object |
| Selector | Query on labels; how Services and Deployments find Pods |
| Annotation | Extra information that is not used for selecting |

## Networking

| Object | Meaning |
|---|---|
| Service | Stable name and address for a changing set of Pods |
| ClusterIP | Service reachable only inside the cluster (default) |
| NodePort | Service opened on a port of every node |
| LoadBalancer | Service with an external load balancer |
| Headless Service | No single address; DNS returns the Pods (used by StatefulSets) |
| EndpointSlice | The list of Pod addresses behind a Service |
| Ingress | HTTP routing rules by host and path |
| Ingress controller | The software that carries those rules out (Traefik) |
| Gateway API | Newer routing model: GatewayClass, Gateway, HTTPRoute |
| NetworkPolicy | Firewall rules between Pods, in (ingress) and out (egress) |

## Configuration and storage

| Object | Meaning |
|---|---|
| ConfigMap | Non-secret settings |
| Secret | Sensitive values; base64-encoded, which is **not** encryption |
| Volume | Storage attached to a Pod; `emptyDir` lasts as long as the Pod |
| PersistentVolume (PV) | A real piece of storage |
| PersistentVolumeClaim (PVC) | A request for storage |
| StorageClass | The kind of storage, and how to create it on demand |

## Health and resources

| Term | Meaning |
|---|---|
| Startup probe | Has the app finished starting? |
| Readiness probe | Can it take traffic now? If not, it is removed from the Service |
| Liveness probe | Is it stuck? If so, restart the container |
| Request | Resources reserved for scheduling |
| Limit | Maximum allowed; too much memory gets the container killed |
| QoS class | Guaranteed, Burstable or BestEffort; affects who is evicted first |
| ResourceQuota | Total cap for a namespace |
| LimitRange | Defaults and bounds per container |
| Metrics Server | Supplies CPU and memory readings |
| HPA | Adds or removes Pods based on metrics |

## Scheduling

| Term | Meaning |
|---|---|
| nodeSelector / node affinity | Attract Pods to certain nodes |
| Pod affinity / anti-affinity | Place Pods near or away from other Pods |
| Taint and toleration | A node repels Pods unless they tolerate it |
| Topology spread | Spread copies evenly |
| PriorityClass | Which Pods matter more |
| PodDisruptionBudget | Minimum Pods kept up during planned disruption |
| Drain / cordon | Empty a node / stop new Pods landing on it |

## Security

| Term | Meaning |
|---|---|
| ServiceAccount | Identity of a Pod |
| Role / ClusterRole | A set of permissions, in a namespace / cluster-wide |
| RoleBinding / ClusterRoleBinding | Gives those permissions to someone |
| securityContext | How a container runs: user, privileges, filesystem |
| Pod Security Admission | Enforces security levels on a namespace |

## Extending Kubernetes

| Term | Meaning |
|---|---|
| CRD | Adds a new object type (Argo CD's `Application` is one) |
| Operator / controller | Software that acts on those objects |
| Admission control | Checks or changes objects before they are saved |
