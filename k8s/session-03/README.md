# Session 3: all of Clusterboard, on the cluster

Session 2 ran API alone, with no Db and no way in but a port-forward. This
directory is all of Clusterboard, each component a Deployment, configured by a
ConfigMap and a Secret, with Db's data on a PersistentVolumeClaim and
Kubernetes Services joining them. Open the dashboard once it is running: the
replica name now changes between three pods, on your one node.

## What this directory contains

| File             | What it is                                                                                 |
| ---------------- | ------------------------------------------------------------------------------------------ |
| `configmap.yaml` | The ConfigMap `clusterboard`: where Db and API are, and Worker's interval.                 |
| `secret.yaml`    | The Secret `db`: Db's password. A skeleton.                                                |
| `db.yaml`        | Db: a PersistentVolumeClaim, a Deployment, and a ClusterIP Kubernetes Service. A skeleton. |
| `api.yaml`       | API: a Deployment of three replicas, and a ClusterIP Kubernetes Service. A skeleton.       |
| `worker.yaml`    | Worker: a Deployment, and no Kubernetes Service. A skeleton.                               |
| `web.yaml`       | Web: a Deployment, and a NodePort Kubernetes Service. A skeleton.                          |

## What changed from Session 2

`api.yaml` is Session 2's, grown. Every change in the diff is one of these:

- **replicas** is three.
- **Db's settings** arrive as environment variables, as under compose:
  `PGHOST`, `PGDATABASE`, and `PGUSER` from the ConfigMap, and `PGPASSWORD`
  from the Secret.
- **Probes**: a readiness probe and a liveness probe, which you write.
- **A Kubernetes Service**, `api`, so Web can reach API by name.
- **A topology spread constraint**, asking the scheduler to prefer a different
  node for each replica. It is a preference, not a rule: on your one node all
  three share it, and on a busy cluster two can still share a node. Both are
  normal scheduling, not a fault.
- **The selector is a gap.** Session 2 gave you `matchLabels`; here you write
  it, in every Deployment and Kubernetes Service.
- The port and `NODE_NAME` are filled in, as in Session 2. The image is a gap
  again, because it is yours.

Everything else is new. Session 2's directory is unchanged: the two repeat
each other on purpose, so the diff is the lesson. Your Session 2 Deployment is
also called `api`, so applying this directory's `api.yaml` updates it rather
than adding a second.

## Compose to Kubernetes

What each object here replaced in `app/compose.yaml`. A homework asks you to
reproduce this table from memory.

| Compose                                                          | Kubernetes                                                                        |
| ---------------------------------------------------------------- | --------------------------------------------------------------------------------- |
| A compose service (`web`, `api`, `worker`, `db`)                 | A Deployment, which keeps its replicas running                                    |
| `docker compose up --scale api=3`                                | `replicas: 3`                                                                     |
| `restart: unless-stopped`                                        | The Deployment replacing a pod that is gone, on any node                          |
| `environment:` entries that are not secret                       | The ConfigMap `clusterboard`, read with `configMapKeyRef`                         |
| `POSTGRES_PASSWORD` in `app/.env`                                | The Secret `db`, read with `secretKeyRef`                                         |
| `NODE_NAME` in `app/.env`, one value for everything              | `NODE_NAME` from the Downward API, each pod's own node                            |
| The named volume `db-data`                                       | The PersistentVolumeClaim `db-data`, on the local-path StorageClass               |
| The compose service name `db` or `api`, answered by Docker's DNS | The ClusterIP Kubernetes Service `db` or `api`, answered by cluster DNS           |
| The network `clusterboard`                                       | Your namespace: inside it, a bare name like `db` finds that Kubernetes Service    |
| `ports: "8000:8080"` on `web`, one port on your own VM           | The NodePort Kubernetes Service `web`, one port on every node                     |
| No `ports:` on `worker`                                          | No Kubernetes Service for Worker                                                  |
| `healthcheck:` on `web`                                          | `readinessProbe` and `livenessProbe` on Web, and on API, which had no healthcheck |
| `depends_on:`                                                    | Nothing. Each component retries or is restarted, and readiness holds traffic back |

## Fill in the TODOs

In the session, fill `api.yaml` only: replicas, image, the Deployment
selector, both probes, and the api Kubernetes Service selector. Apply the
directory once with every gap open, so you see a Deployment refused and a
Kubernetes Service accepted. `task session-3:load` then loads the other
objects, from `k8s/session-03-answers/`.
A Deployment selector cannot be left empty: the API server refuses the
object. A Kubernetes Service selector can, and the db and web ones arrive
empty so you can set them.

Homework 3 fills every gap below, from these blank files, unaided.

Every file but `configmap.yaml` is a manifest skeleton. The gaps:

- **secret.yaml, password**: Db's password, under `stringData`, made with
  `openssl rand -hex 16`. Once filled in, do not commit the file.
- **Every Deployment, selector**: `matchLabels`, matching the labels on that
  Deployment's own pod template.
- **Every Kubernetes Service, selector**: the labels of the pods it sends
  traffic to. Its `selector` takes them directly, with no `matchLabels`.
- **db.yaml, the claim**: the `data` volume in Db's pod is a
  `persistentVolumeClaim`, whose `claimName` is the PersistentVolumeClaim at the
  top of the file.
- **api.yaml, replicas**: three, so served-by names three replicas in turn.
- **api.yaml, web.yaml, worker.yaml, image**: your images, as in Session 2.
  See [docs/images.md](../../docs/images.md).
- **api.yaml, readinessProbe and livenessProbe**: "Readiness and liveness",
  below, says what each should ask; Web's probes in `web.yaml` show the form.
- **web.yaml, type**: the type that opens a port on every node.

Selectors are how every piece of Kubernetes finds every other, and little
checks that they agree. A Deployment whose selector misses its own pod template
is refused; a Kubernetes Service whose selector misses is created, and quietly
sends its traffic nowhere.

Applied with its gaps open, the ConfigMap, the Secret, the claim, and the three
Kubernetes Services are created, and every Deployment is refused:

```
Deployment.apps "api" is invalid: [spec.selector: Invalid value: {}: empty selector is invalid for deployment, spec.template.spec.containers[0].image: Required value]
```

With everything but the password filled in, every pod except Web's sits in
`CreateContainerConfigError`, and `kubectl describe pod` says why:

```
Error: couldn't find key password in Secret alex/db
```

Add the password and apply the Secret, `kubectl apply -f
k8s/session-03/secret.yaml`. The pods start without being deleted: the kubelet
keeps retrying.

With a Kubernetes Service's selector left out, nothing is behind it, and
`kubectl describe service <name>` shows an empty `Endpoints` line. What you see
depends on which one:

- **web**: every pod can be `1/1 Running`, and the dashboard does not load at
  all: nothing answers on the NodePort, which has no pod to send to.
- **db**: Db's pod is `1/1 Running`, but API's replicas stay `0/1`, because
  their readiness probe asks Db, and Worker restarts. The dashboard loads, and
  its calls to API get `504 Gateway Time-out` from Web.
- **api**: every pod `1/1 Running`, and the dashboard's calls to API get
  `504 Gateway Time-out` from Web.

On your cluster, a connection to a Kubernetes Service with no pod behind it is
neither refused nor answered: it waits. Web's nginx gives up after 3 seconds,
and says `504`.

## Apply it

In the session, apply `api.yaml` alone, after `task session-3:load`:

```sh
kubectl apply -f k8s/session-03/api.yaml
kubectl get pods -o wide --watch     # Ctrl-C once every pod is 1/1 Running
```

Do not apply the whole directory in the session. Your `db.yaml`, `web.yaml`, and
`worker.yaml` are still skeletons, and applying them over the objects the
load made strips those objects back toward the skeletons: Web's
Kubernetes Service, for one, loses its NodePort. Set the db and web Kubernetes
Service selectors in the cluster instead, with `kubectl edit service db` and
`kubectl edit service web`. In homework 3, where you fill every file,
`kubectl apply -f k8s/session-03/` applies them all.

Db pulled Postgres and started when you loaded it. Worker exits if Db is not
answering when it starts, so it restarts until db's selector is set. API's
three replicas start at once and show `0/1` until each reaches Db, the readiness
probe holding traffic back, and none can until db's Kubernetes Service selects
Db's pod. In homework 3, applying the whole directory, you see all of it in one
watch. Nothing waits, as `depends_on:` made it under compose; each retries, or is
restarted, until it works. `-o wide` shows each pod's node: all on your own
VM, the only one.

## Open the dashboard

A NodePort Kubernetes Service opens the same port on every node, and sends
what arrives to Web, wherever it runs. Kubernetes picked the port:

```sh
kubectl get service web
```

```
NAME   TYPE       CLUSTER-IP      EXTERNAL-IP   PORT(S)          AGE
web    NodePort   10.43.228.116   <none>        8080:30876/TCP   2m51s
```

`8080:30876` means port 30876 on every node leads to the Kubernetes Service's
port 8080. Kubernetes picks the port from 30000 to 32767, so yours differs.
Open it in your browser:
[Open a page in your browser](../../docs/setup.md#open-a-page-in-your-browser)
says how for a NodePort. Refresh a few times. The replica name changes as
API's Kubernetes Service picks a replica per request, and the hit count climbs.
The node stays your own VM.

## Readiness and liveness

A probe is a question the kubelet asks a container, again and again:

- **Readiness: can you serve right now?** A pod that fails it stays running,
  but its Kubernetes Service stops sending it traffic until it passes again.
- **Liveness: are you alive at all?** A container that fails it is killed and
  restarted.

API's `/healthz` asks Db, so it answers 503 while Db is unreachable: the right
readiness check, the wrong liveness check. As liveness, it would restart every
API replica, again and again, while Db was gone, which cannot bring Db back. So
API's liveness probe asks only whether API is listening on its port. Web's
`/healthz` depends on nothing, so both of Web's probes use it.

See it. Take Db away:

```sh
kubectl scale deployment db --replicas=0
kubectl get pods --watch
```

Within half a minute API's replicas go to `0/1`, still `Running`, with no
restarts. (A probe that times out instead of saying `503` means an API image
from before 6 December 2026: see Session 3's "Before you start".) `kubectl describe pod <one of them>` shows `Readiness probe failed: HTTP probe
failed with statuscode: 503`. (Describe one pod by name: with `-l app=api`,
matching three, kubectl leaves the Events out.) The api Kubernetes Service has
no ready replica to send to, so the dashboard's calls to API get
`504 Gateway Time-out`. Worker
keeps running, logging that it cannot write a heartbeat. Bring Db back:

```sh
kubectl scale deployment db --replicas=1
```

API's replicas become ready by themselves within seconds, and the hit count
carries on: Db's data is on the claim, not in the pod.

A readiness probe asking the wrong question fails the same way. Point API's
at `/health`, a path it does not serve, instead of `/healthz`, and apply
`api.yaml` again. One new replica stays `0/1` and `Running`, with no restarts,
even with Db up. The rollout waits for it, and the old replicas keep serving.
`kubectl describe pod <the new one>` shows why:

```
    Readiness:      http-get http://:http/health delay=0s timeout=1s period=5s successThreshold=1 failureThreshold=3
...
  Warning  Unhealthy  5s (x6 over 25s)  kubelet            spec.containers{api}: Readiness probe failed: HTTP probe failed with statuscode: 404
```

`404`, not `503`: API is fine; the question is wrong. Applied that way from the
start, with no old replicas to fall back on, every API replica sits at `0/1`
and the dashboard gets `504`, as with Db gone. Put the path back, and apply
again.

## A Secret is encoded, not encrypted

```sh
kubectl get secret db -o yaml                                   # data.password is base64
kubectl get secret db -o jsonpath='{.data.password}' | base64 -d  # and there it is
```

Base64 is an encoding: anyone who can read the Secret, or a committed
`secret.yaml`, can read the password. What protects a Secret is who may read
it. How you would keep a password safe in production is a question you will be
asked.

## Worker has no Kubernetes Service

Worker listens on nothing, so there is nothing to send traffic to. As under
compose, you see it only through its logs and the heartbeats it writes, shown
on the dashboard.

```sh
kubectl logs deployment/worker --follow
```

## Db, and where its data lives

Delete Db's pod, and its replacement comes back with the hit count intact:

```sh
kubectl delete pod -l app=db
kubectl get pods -l app=db -o wide
```

Note its node: the same one. On one node it could go nowhere else, but it
would not go anywhere else on a cluster of many either. The local-path
StorageClass kept Db's data in a directory on the node where Db first ran, and
the PersistentVolume holding it is pinned there for good, by its node
affinity. The claim is bound to that PersistentVolume, so the scheduler puts Db
back there. The claim names the node:

```sh
kubectl get pvc db-data -o jsonpath='{.metadata.annotations.volume\.kubernetes\.io/selected-node}'
```

The PersistentVolume belongs to the whole cluster, so `alex` cannot read it.
As the cluster's administrator you can, and see the pin:

```sh
kubectl --context admin get pv -o jsonpath='{.items[0].spec.nodeAffinity}'
```

```
{"required":{"nodeSelectorTerms":[{"matchExpressions":[{"key":"kubernetes.io/hostname","operator":"In","values":["alex-vm"]}]}]}}
```

Now suppose Db's node is taken out of use, as a drain does before maintenance.
Cordon it, which stops anything new being scheduled there, and delete Db's pod:

```sh
kubectl --context admin cordon <your node>
kubectl delete pod -l app=db
kubectl get pods -l app=db --watch
```

The old pod stops, and its replacement stays `Pending`. `kubectl describe pod
-l app=db` says why:

```
0/1 nodes are available: 1 node(s) were unschedulable. preemption: 0/1 nodes are available: 1 Preemption is not helpful for scheduling.
```

On your cluster there is no other node. On the course's first cluster, five
nodes, the same steps gave this, every other node ruled out by the
PersistentVolume's pin:

```
0/5 nodes are available: 1 node(s) were unschedulable, 4 node(s) didn't match PersistentVolume's node affinity. preemption: 0/5 nodes are available: 5 Preemption is not helpful for scheduling.
```

Either way, Db's data is on one node, and Db cannot start anywhere else. Every
API replica goes to `0/1`, and the dashboard's calls to API fail. This is on
purpose: [ADR 0001](../../docs/adr/0001-local-path-storage-for-postgres.md)
says why the course uses storage that does this. Put the node back in use, and
Db comes back where its data is, hit count and all:

```sh
kubectl --context admin uncordon <your node>
```

What you would do about this in production, and why Db is a Deployment and not
a StatefulSet, are research homework.

## Clean up

Clear your namespace before Session 4, which starts from empty:

```sh
task clear
```

That deletes every Clusterboard object, and Db's claim, and with it Db's data:
the local-path StorageClass deletes a PersistentVolume once nothing claims it.
It keeps `student-token`, the Secret behind your kubeconfig. Never clear the
namespace with an `--all` that covers Secrets.
