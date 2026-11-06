# Session 2: API alone, on the cluster

Your first Kubernetes workload: one Deployment running API. No Web, Worker, Db,
or Kubernetes Service. Delete its pod, and watch Kubernetes replace it.

## What this directory contains

| File       | What it is                                                                 |
| ---------- | -------------------------------------------------------------------------- |
| `api.yaml` | A Deployment of API, with the configuration it needs to start. A skeleton. |

This is the first directory, so nothing changed from a previous session. It
replaces the `api` compose service in `app/compose.yaml`:

| Compose                                    | Here                                                       |
| ------------------------------------------ | ---------------------------------------------------------- |
| `image:`, built on your Student VM         | `image:`, pulled from Docker Hub by the node               |
| `docker compose up --scale api=3`          | `replicas:`, kept true by the Deployment                   |
| `restart: unless-stopped`                  | The Deployment replacing a pod that is gone                |
| `NODE_NAME` from `app/.env`, one value     | `NODE_NAME` from the Downward API, the pod's own node      |
| The container ID as the replica name       | `REPLICA_NAME` from the Downward API, the pod's own name   |
| `PGHOST: db` and the rest of Db's settings | Nothing yet. There is no Db on the cluster until Session 3 |

## Fill in the TODOs

`api.yaml` is a manifest skeleton: four fields worth thinking about are
`# TODO` comments saying what goes there:

- **replicas**: how many replicas of API to keep running. One, for now.
- **image**: your API image, as `<repository>:api-v1.0.0`: your own
  `your-docker-hub-user/k8s-workshop`, or the fallback,
  `platform1298/k8s-workshop`, if your push failed. Only the repository
  differs. See [docs/images.md](../../docs/images.md).
- **ports**: the port API listens on. `app/api/Dockerfile` says which.
- **NODE_NAME**: the pod's node, from the Downward API. `REPLICA_NAME` above it
  shows how.

Each gap left open fails in a way worth reading. Without an image, the cluster
refuses the Deployment outright:

```
The Deployment "api" is invalid: spec.template.spec.containers[0].image: Required value
```

Without `NODE_NAME` it is accepted, and its pod starts, exits, and restarts,
over and over: `kubectl get pods` shows `Error` or `CrashLoopBackOff`, and the
restart count climbing. `kubectl logs deployment/api` says why:

```
NODE_NAME is not set: it must name the Student VM or the node
```

With an image that does not exist, it is accepted, but the pod never starts.
It shows `ErrImagePull` and `ImagePullBackOff` in turn, as the node retries,
waiting longer each time. There are no logs, since nothing ran.
`kubectl describe pod <the pod>` says why, under Events at the bottom. A tag
that does not exist, `api-v1.0` for `api-v1.0.0`:

```
Failed to pull image "platform1298/k8s-workshop:api-v1.0": ... docker.io/platform1298/k8s-workshop:api-v1.0: not found
```

A repository that does not exist, or is private, `k8s-worksop`:

```
Failed to pull image "platform1298/k8s-worksop:api-v1.0.0": ... pull access denied, repository does not exist or may require authorization: server message: insufficient_scope: authorization failed
```

Fix the image in `api.yaml` and apply again. [The diagnostic
ladder](../../docs/diagnostic-ladder.md) is the order to look in, for every
failure.

## Or start from a generated manifest

Nobody writes a Deployment from a blank file at work. kubectl writes one,
creating nothing, if you ask for a client-side dry-run as YAML:

```sh
kubectl create deployment api \
  --image=platform1298/k8s-workshop:api-v1.0.0 --port=8080 \
  --dry-run=client -o yaml > my-api.yaml
```

`--dry-run=client` builds the object on your machine and sends it nowhere, so
it works without a cluster. Compare `my-api.yaml` with `api.yaml`: it has the
replicas, image, port, and labels. It names the container after the image, not
`api`, carries empty fields you can delete (`creationTimestamp: null`,
`resources: {}`, `status: {}`), and has no `env:`. Nothing generic knows API
needs `NODE_NAME`; that is your part. Generate, then edit: that is how working
engineers do it.

## Apply it

Your kubeconfig names your namespace, so nothing here does. Apply the whole
directory, not one file: from Session 3 each directory holds several manifests
that belong together.

```sh
kubectl apply -f k8s/session-02/
kubectl get pods --watch            # Ctrl-C once the pod is Running
kubectl get pods -o wide            # which node did it land on?
kubectl logs deployment/api         # the replica name and node it serves as
```

`kubectl get nodes` is Forbidden to you, yet `-o wide` shows your pod's node:
you may see where your workloads run, but not the cluster itself.

## Ask API who is serving

With no Kubernetes Service yet, reach the pod through kubectl. In a second
terminal:

```sh
kubectl port-forward deployment/api 8080:8080
```

Then, back in the first:

```sh
curl -s localhost:8080/api/served-by
```

```json
{"error":"Db unavailable","served_by":{"replica":"api-9fd57d7dd-hxr52","node":"ip-10-200-0-14.ec2.internal","version":"v1.0.0"}}
```

`-s` hides the status line; `curl -si` shows it: `503 Service Unavailable`.
The 503 and the error are both correct: with no Db here, API cannot count the
hit. It still says who served you: a replica named after its pod, on a cluster
node. Db and the hit count arrive in Session 3.

## Delete the pod, and watch it come back

```sh
kubectl get pods --watch            # leave this running in one terminal
kubectl delete pod -l app=api       # and run this in another
```

The watch shows the old pod terminating and a new one, with a new name,
starting. You never asked: the Deployment wants one replica, sees none, and
makes one.

Ask again. `curl` gets an empty reply, and the port-forward exits with
`error: lost connection to pod`. `port-forward deployment/api` never forwarded
to the Deployment: it picked one pod at start, and that pod is gone. Restart the
port-forward and ask again. The replica name has changed, and maybe the node.

Under compose, an exited container came back because its restart policy told
Docker on your Student VM to restart it. This pod was not restarted. It was
replaced, by a controller watching the whole cluster, and the new one could
have landed on any node.

## Clean up

Leave it running if Session 3 is next. Otherwise:

```sh
kubectl delete -f k8s/session-02/
```
