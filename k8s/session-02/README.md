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
| `image:`, built on your own VM by Docker   | `image:`, pulled from Docker Hub by the node's containerd  |
| `docker compose up --scale api=3`          | `replicas:`, kept true by the Deployment                   |
| `restart: unless-stopped`                  | The Deployment replacing a pod that is gone                |
| `NODE_NAME` from `app/.env`, one value     | `NODE_NAME` from the Downward API, the pod's own node      |
| The container ID as the replica name       | `REPLICA_NAME` from the Downward API, the pod's own name   |
| `PGHOST: db` and the rest of Db's settings | Nothing yet. There is no Db on the cluster until Session 3 |

## Fill in the image

`api.yaml` is a manifest skeleton with one TODO: the image, between the quotes.
Use the one you pushed, `your-docker-hub-user/k8s-workshop:api-v1.0.0`, or the
course's `platform1298/k8s-workshop:api-v1.0.0` if you didn't. Only the
repository differs. See [docs/images.md](../../docs/images.md).

Each mistake fails in a way worth reading. Left empty, the cluster refuses the
Deployment outright:

```
The Deployment "api" is invalid: spec.template.spec.containers[0].image: Required value
```

With an image that does not exist, it is accepted, but the pod never starts.
It shows `ErrImagePull` and `ImagePullBackOff` in turn, as the node retries,
waiting longer each time. There are no logs, since nothing ran.
`kubectl describe pod -l app=api` says why, under Events at the bottom. A tag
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
needs `NODE_NAME`: applied as it is, its pod would crash-loop with
`NODE_NAME is not set`. Generate, then edit: that is how working engineers do
it.

## Apply it, and replace its pod

The commands, in order, are in Session 2's
[*Deploy API alone, then delete its pod*](../../curriculum/sessions/session-02.md#deploy-api-alone-then-delete-its-pod).
Your kubeconfig names your namespace, so nothing here does. Apply the whole
directory, not one file: from Session 3 each directory holds several manifests
that belong together.

Under compose, an exited container came back because its restart policy told
Docker on your own VM to restart it. A deleted pod is not restarted. It is
replaced, by a controller watching the whole cluster. On a cluster of several
nodes the new one can land on any of them; yours has one.

## Clean up

Leave it running if Session 3 is next. Otherwise:

```sh
kubectl delete -f k8s/session-02/
```
