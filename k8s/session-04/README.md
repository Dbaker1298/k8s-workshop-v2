# Session 4: operate it

This session runs Clusterboard: size each component, scale API, update it from
v1.0.0 to v2.0.0 while it serves, roll it back, and route by path through
Traefik. Each change shows on the dashboard: replica name, node, and version
colour.

## What this directory contains

| File                | What it is                                                                                 |
| ------------------- | ------------------------------------------------------------------------------------------ |
| `configmap.yaml`    | The ConfigMap `clusterboard`, unchanged.                                                   |
| `secret.yaml`       | The Secret `db`, unchanged. A skeleton.                                                    |
| `db.yaml`           | Db: a PersistentVolumeClaim, a Deployment, and a ClusterIP Kubernetes Service.             |
| `api.yaml`          | API: a Deployment of three replicas, and a ClusterIP Kubernetes Service. A skeleton.       |
| `worker.yaml`       | Worker: a Deployment, and no Kubernetes Service. A skeleton.                               |
| `web.yaml`          | Web: a Deployment, and a NodePort Kubernetes Service. A skeleton.                          |
| `ingress.yaml`      | An Ingress: `/api` to API and `/` to Web, through Traefik. A skeleton.                     |
| `loadbalancer.yaml` | A LoadBalancer Kubernetes Service, `web-lb`, in front of Web. It never gets an address.    |

## What changed from Session 3

Every change from Session 3's files is one of these:

- **Requests and limits** on every container (`resources:`). You write API's
  and Web's limits.
- **API's rolling update is slowed so you can watch.** `strategy:` replaces one
  replica at a time, and `minReadySeconds: 10` holds each new one ten seconds
  before the next.
- **API's topology spread constraint gained `matchLabelKeys`.** Without it, a
  rolling update spreads new replicas around the old ones, so two new ones can
  land on one node.
- **`ingress.yaml` and `loadbalancer.yaml` are new.** The NodePort Kubernetes
  Service `web` is still there, and still works.
- **Session 3's gaps are filled in**: the selectors, API's replicas and probes,
  Db's claim, and Web's Kubernetes Service type. The images and the password are
  gaps again, because they are yours.

Session 3's directory is unchanged and still applies on its own. The objects here
share its names, so applying this directory over a running Session 3 updates
them in place: Db keeps its claim, and the hit count carries on.

## Fill in the TODOs

- **secret.yaml, password**: the password of the Db running in your namespace,
  if one is. Postgres set it when it first created its data, which is on the
  claim this directory keeps, and a new password locks API and Worker out of Db.
  If the instructor's warm-up filled an empty namespace, that Db's password is
  not yours, so read it from the cluster rather than from memory:
  `kubectl get secret db -o jsonpath='{.data.password}' | base64 -d`. With no Db
  running, make one up.
- **api.yaml, web.yaml, worker.yaml, image**: your images, at v1.0.0.
- **api.yaml and web.yaml, limits**: each pod Burstable, and Web's memory at 64Mi.
  Db's and Worker's `resources:` show how they are written.
- **ingress.yaml, host**: a name yours alone, `<your namespace>.localhost`. Your
  namespace is `kubectl config view --minify -o jsonpath='{..namespace}'`. A host
  under `localhost` looks like a mistake in a manifest; it is not. See below for
  why.
- **ingress.yaml, paths**: requests for `/api` to API, everything else to Web. Run
  `kubectl explain ingress.spec.rules.http.paths` for the fields.

Applied with its gaps open, the skeleton creates everything except the three
Deployments with no image and the Ingress with no paths, one error each:

```
Error from server (Invalid): error when creating "k8s/session-04/api.yaml": Deployment.apps "api" is invalid: spec.template.spec.containers[0].image: Required value
Error from server (Invalid): error when creating "k8s/session-04/ingress.yaml": Ingress.networking.k8s.io "clusterboard" is invalid: spec.rules[0].http.paths: Required value
Error from server (Invalid): error when creating "k8s/session-04/web.yaml": Deployment.apps "web" is invalid: spec.template.spec.containers[0].image: Required value
Error from server (Invalid): error when creating "k8s/session-04/worker.yaml": Deployment.apps "worker" is invalid: spec.template.spec.containers[0].image: Required value
```

## Apply it

If Session 3 is still running, first ask its pods' quality of service class:

```sh
kubectl get pods -o custom-columns=NAME:.metadata.name,QOS:.status.qosClass
```

Every one is `BestEffort`: Session 3 said nothing about resources. Now apply
this directory, and ask again:

```sh
kubectl apply -f k8s/session-04/
kubectl rollout status deployment/api
kubectl get pods -o custom-columns=NAME:.metadata.name,QOS:.status.qosClass
```

```
NAME                     QOS
api-6cf5bc4984-9wsm5     Burstable
api-6cf5bc4984-r4slg     Burstable
api-6cf5bc4984-rhk6n     Burstable
db-599676cd48-4pnxj      Guaranteed
web-6c89549cd4-ln7w8     Burstable
worker-7b5f9f79c-bw7w6   Burstable
```

Every pod was replaced, because a change to `resources:` changes the pod
template. Db stopped before its replacement started (its strategy is still
`Recreate`), so the dashboard's calls to API may fail for a few seconds. API's
replicas were replaced one at a time, never all stopped at once.

## Requests, limits, and quality of service

A container's **request** is what the scheduler reserves for it on a node. A
pod goes only on a node with enough unreserved CPU and memory for all its
requests; a pod that fits on no node stays `Pending`. A container's **limit** is
the most it may use. At its CPU limit it is slowed; past its memory limit it is
killed.

What you set decides the pod's **quality of service class**:

| Class          | When                                                                   | Here                   |
| -------------- | ---------------------------------------------------------------------- | ---------------------- |
| **Guaranteed** | Every container has CPU and memory limits, and requests equal to them  | Db                     |
| **Burstable**  | Anything in between                                                    | API, Web, Worker       |
| **BestEffort** | No requests or limits on any container                                 | Every pod in Session 3 |

When a node runs short of memory, the kubelet evicts pods, starting with those
using more than they requested. A BestEffort pod requested nothing, so it is
always among them; a Guaranteed pod can never use more than it requested, so it
never is. Priority, and how far over its request a pod is, order the rest.

Db is Guaranteed because losing it takes API and Worker down too, and it cannot
move nodes anyway. The others ask for about what they use, and may use a little
more. See what they use:

```sh
kubectl top pods
```

```
NAME                     CPU(cores)   MEMORY(bytes)
api-6cf5bc4984-bbxml     1m           6Mi
api-6cf5bc4984-nxcp6     1m           4Mi
api-6cf5bc4984-r2xfw     1m           4Mi
db-599676cd48-mg7jg      2m           27Mi
web-6c89549cd4-klbfz     1m           4Mi
worker-7b5f9f79c-f7k29   1m           4Mi
```

`1m` is a thousandth of a CPU. `kubectl describe pod -l app=api` shows the
requests, the limits, and `QoS Class: Burstable`.

## A limit at work

Web's container may use 64Mi of memory. The kernel enforces it, and you can see
the number from inside the container:

```sh
kubectl exec deploy/web -- cat /sys/fs/cgroup/memory.max
```

```
67108864
```

That is 64Mi in bytes; Web uses about 5Mi. Now run something in Web that wants
100MB: `tail`, with no line breaks to stop at, holds everything it reads.

```sh
kubectl exec deploy/web -- sh -c 'head -c 100m /dev/zero | tail'
```

```
command terminated with exit code 137
```

Nothing in `tail` failed. The kernel killed it for passing Web's limit: 137 is
128 plus 9, the kill signal. Every process in the container goes together,
nginx included, so Web itself was killed, and the kubelet restarted it.

```sh
kubectl get pods -l app=web
kubectl describe pod -l app=web | grep -A 3 'Last State'
```

```
NAME                   READY   STATUS    RESTARTS     AGE
web-6c89549cd4-klbfz   1/1     Running   1 (6s ago)   72s
    Last State:     Terminated
      Reason:       OOMKilled
      Exit Code:    137
```

OOM is out of memory. The limit stopped Web, not the node, which had gigabytes
to spare, and the dashboard was down for those few seconds. A container at its
CPU limit is not killed, only held back, so it runs slower.

## A request no node can meet

The nodes have 8GB of memory each. Ask for 16Gi for Worker, with a matching
limit, since a request may not exceed its limit:

```sh
kubectl set resources deployment worker --requests=memory=16Gi --limits=memory=16Gi
kubectl rollout status deployment/worker
```

```
Waiting for deployment "worker" rollout to finish: 1 old replicas are pending termination...
```

It waits there for good (Ctrl-C). The new replica is `Pending`, and the old one
still `Running`:

```sh
kubectl get pods -l app=worker
```

```
NAME                     READY   STATUS    RESTARTS   AGE
worker-5b5678797-m4j4j   0/1     Pending   0          20s
worker-7b5f9f79c-bw7w6   1/1     Running   0          66s
```

`kubectl describe pod` on the `Pending` one says why, under Events:

```
0/5 nodes are available: 5 Insufficient memory. preemption: 0/5 nodes are available: 5 Preemption is not helpful for scheduling.
```

No node has 16Gi unreserved, so the scheduler has nowhere to put it. Heartbeats
never stopped: a rolling update stops the old pod only once its replacement is
ready, and this one never will be. Undo it:

```sh
kubectl rollout undo deployment/worker
```

## Scale API

The dashboard asks API who is serving on each page load and each **Ask again**.
Press it a few times: the replica name varies among three, each with its node.
Now ask for five replicas:

```sh
kubectl scale deployment api --replicas=5
kubectl get pods -l app=api -o wide
```

```
NAME                   READY   STATUS    RESTARTS   AGE    IP           NODE                          NOMINATED NODE   READINESS GATES
api-6cf5bc4984-b4b2p   1/1     Running   0          11s    10.42.0.60   ip-10-200-0-10.ec2.internal   <none>           <none>
api-6cf5bc4984-bbxml   1/1     Running   0          112s   10.42.5.90   ip-10-200-0-13.ec2.internal   <none>           <none>
api-6cf5bc4984-bs226   1/1     Running   0          11s    10.42.1.96   ip-10-200-0-11.ec2.internal   <none>           <none>
api-6cf5bc4984-nxcp6   1/1     Running   0          2m9s   10.42.3.85   ip-10-200-0-14.ec2.internal   <none>           <none>
api-6cf5bc4984-r2xfw   1/1     Running   0          102s   10.42.4.91   ip-10-200-0-12.ec2.internal   <none>           <none>
```

The spread constraint prefers different nodes, but promises no number on any.
Ask again a dozen times, and five replica names come back. Now one:

```sh
kubectl scale deployment api --replicas=1
```

Every answer comes from the same replica, on one node, as under compose. Put it
back to three with `kubectl scale deployment api --replicas=3`.

`kubectl scale` changed the Deployment in the cluster, not `api.yaml`, which
still says three; applying the directory again puts it back to three. The file is
what you keep in git, so at work you change the file and apply it.

## Route by path with an Ingress

The NodePort gives each of you your own port, on every node. An Ingress shares
one port, 80, across the cohort. Traefik, the ingress controller RKE2 runs on
every node, reads every Ingress in the cluster and sends each request to the
Kubernetes Service whose rule matches its host and path.

Everyone's rules share Traefik, so each needs a host its owner's alone, or two
students' `/` would collide. The host in `ingress.yaml`,
`<your namespace>.localhost`, looks wrong for a cluster, and is deliberate. Your
browser resolves any name under `localhost` to your laptop, where the forward
takes the request, host name and all, to port 80 on a node. Traefik never looks
the name up: it only reads it.

Apply the Ingress only once its host is set. A rule with no host matches every
host, so a half-filled `ingress.yaml`, paths and no host, can take requests
meant for other students' names. If you applied one, delete it at once with
`kubectl delete ingress clusterboard`, then fill the host and apply again.

```sh
kubectl get ingress
```

Shown here for the namespace `david2`; yours names your own.

```
NAME           CLASS     HOSTS              ADDRESS   PORTS   AGE
clusterboard   traefik   david2.localhost             80      2m9s
```

Start the [Ingress forward](../../docs/browser-access.md#ingress), and open
`http://<your namespace>.localhost:18081` in Chrome, Edge, or Firefox: the
dashboard. `18081` is your laptop's end of the forward, which the cluster never
sees; on the cluster, the whole cohort shares port 80. The two paths go to
different places:

```sh
kubectl describe ingress clusterboard
```

```
Rules:
  Host              Path  Backends
  ----              ----  --------
  david2.localhost
                    /api   api:http (10.42.3.85:8080,10.42.5.90:8080,10.42.4.91:8080 + 2 more...)
                    /      web:http (10.42.3.86:8080)
```

Web serves the page, but its calls to `/api/served-by` now go from Traefik
straight to API, not through Web's nginx as on the NodePort. The longest matching
path wins, so `/api` is not swallowed by `/`. Both ways in work, with one hit
count.

On your Student VM, `<your namespace>.localhost` means the VM itself, so `curl`
there names a node and sets the host instead:

```sh
curl -H "Host: <your namespace>.localhost" http://10.200.0.10/
```

It prints Web's page, the HTML your browser starts from. A request matching no
rule, such as a mistyped host or none at all, gets Traefik's
`404 page not found`: try `curl http://10.200.0.10/`.

`ingressClassName: traefik` says which ingress controller the rules are for.
Traefik is this cluster's only one, and its class is the default, so an Ingress
naming no class is given `traefik` and works anyway. Write it out regardless: on
a cluster with two ingress controllers, an Ingress that names neither is a guess.

There is no TLS in this workshop: the dashboard is plain `http://`. Traefik also
answers on port 443, which no forward reaches. See it once, from your Student VM:

```sh
curl -vk https://10.200.0.10/
```

`-v` prints the TLS handshake, in lines starting `*`; `-k` lets curl carry on
past a certificate it cannot verify. Look for the server certificate's subject
and issuer: Traefik's own default certificate, issued for no name of yours and by
no authority your Student VM trusts:

```
*  subject: CN=TRAEFIK DEFAULT CERT
*  issuer: CN=TRAEFIK DEFAULT CERT
```

Without `-k`, curl stops there:

```
curl: (60) SSL certificate problem: self-signed certificate
```

You will be asked how you would issue real certificates.

## Roll out v2.0.0

Keep the dashboard open, through the Ingress or the NodePort. API's version is
the large panel at the top: purple for v1.0.0, olive for v2.0.0. Update API's
image, and record why:

```sh
kubectl set image deployment/api api=<repository>:api-v2.0.0
kubectl annotate deployment/api kubernetes.io/change-cause="API v2.0.0"
kubectl rollout status deployment/api
```

```
Waiting for deployment "api" rollout to finish: 1 out of 3 new replicas have been updated...
Waiting for deployment "api" rollout to finish: 2 out of 3 new replicas have been updated...
Waiting for deployment "api" rollout to finish: 1 old replicas are pending termination...
deployment "api" successfully rolled out
```

Each line repeats while it waits. Keep pressing **Ask again**: for about half a
minute the panel flips between purple and olive, then settles on olive. Nearly
every request is answered: an old replica stops only once a new one has been
ready ten seconds, so three replicas serve throughout. One request may still
fail, with `502 Bad Gateway`: a stopping old replica can be sent a request before
Traefik learns it is going. Preventing that is a production question.

```sh
kubectl get replicasets -l app=api -o wide
```

```
NAME             DESIRED   CURRENT   READY   AGE     CONTAINERS   IMAGES                                 SELECTOR
api-55858b6c77   3         3         3       33s     api          platform1298/k8s-workshop:api-v2.0.0   app=api,pod-template-hash=55858b6c77
api-5d5c98657c   0         0         0       4m55s   api          platform1298/k8s-workshop:api-v1.0.0   app=api,pod-template-hash=5d5c98657c
api-68bf5bddfc   0         0         0       5m18s   api          platform1298/k8s-workshop:api-v1.0.0   app=api,pod-template-hash=68bf5bddfc
api-6cf5bc4984   0         0         0       2m39s   api          platform1298/k8s-workshop:api-v1.0.0   app=api,pod-template-hash=6cf5bc4984
```

A Deployment updates by making a new ReplicaSet for the new pod template,
scaling it up and the old one down. The old ones stay, at zero, and make a
rollback quick: Session 3's, Session 3's with its readiness probe on `/health`,
and this directory's, which differs from Session 3's by its resources.
`pod-template-hash` is the label each ReplicaSet adds to its pods, and the one
`matchLabelKeys` spreads by.

```sh
kubectl rollout history deployment/api
```

```
deployment.apps/api
REVISION  CHANGE-CAUSE
2         <none>
3         <none>
4         <none>
5         API v2.0.0
```

Each pod template is one revision, numbered in the order it was last used. 2 is
Session 3's `/health` probe, 3 is Session 3's API, which was 1 until you put
`/healthz` back, 4 is this directory's, and 5 is v2.0.0. Your numbers may differ
with what you did in Session 3. Only v2.0.0 has a cause, because only it was
annotated.

Web and Worker update the same way, with `web=` and `worker=` and their own
v2.0.0 tags. Web's badge is at the bottom of the page, and needs a reload, since
Web serves the page. Worker's is in its section.

## Roll back

v2.0.0 is fine, but pretend it is not:

```sh
kubectl rollout undo deployment/api
kubectl rollout status deployment/api
```

The panel goes back to purple, one replica at a time, in about half a minute,
with at most a request or so failing. `rollout undo` warns that it will not
update the annotation `kubectl apply` keeps: the file and the cluster now
disagree, as the end of this section explains.

```sh
kubectl rollout history deployment/api
```

```
deployment.apps/api
REVISION  CHANGE-CAUSE
2         <none>
3         <none>
5         API v2.0.0
6         <none>
```

Revision 4 has become revision 6. A rollback is not a new version: it scales the
old ReplicaSet back up, and that pod template is renumbered as the newest. That
works only because its image, `api-v1.0.0`, still exists and still means what it
did. A pod template naming `latest` could not be rolled back, since `latest` now
means whatever was pushed last. See [docs/images.md](../../docs/images.md).

Like scaling, `set image` and `rollout undo` change the cluster, not `api.yaml`.
Had you left API at v2.0.0, applying this directory again would roll it back to
v1.0.0, as the file says. At work, the image tag changes in the file, in git, and
applying the file is the rolling update.

## A LoadBalancer that never arrives

```sh
kubectl get service
```

```
NAME     TYPE           CLUSTER-IP      EXTERNAL-IP   PORT(S)          AGE
api      ClusterIP      10.43.110.202   <none>        8080/TCP         5m55s
db       ClusterIP      10.43.24.19     <none>        5432/TCP         5m54s
web      NodePort       10.43.15.131    <none>        8080:32063/TCP   5m54s
web-lb   LoadBalancer   10.43.72.141    <pending>     8080:30952/TCP   3m31s
```

`web-lb` asks for a load balancer. On a cloud, the cloud controller sees the
request, has the cloud build one, and writes its address into `EXTERNAL-IP`.
This cluster runs on AWS, but nothing connects it to AWS: its cloud controller is
not AWS's, and ServiceLB, RKE2's stand-in for one, is switched off. So
`EXTERNAL-IP` stays `<pending>` for as long as the Kubernetes Service exists.
`kubectl describe service web-lb` shows no events: nothing failed, because
nothing tried.

For a real one, the cluster would need AWS's cloud controller running, the nodes
started knowing a cloud controller will set them up, permission in AWS to build
load balancers, and its subnets tagged so the controller knows which to use. And
a load balancer the internet can reach would expose a cluster full of
deliberately broken workloads, which is why this one has none.

It still works. `8080:30952` shows a LoadBalancer Kubernetes Service is also a
NodePort one. From your Student VM, `curl http://10.200.0.10:30952/`, with your
own port, prints Web's page, as `web`'s port does. A load balancer is built on
top of the node ports. Leave `web-lb` applied, and look again before you clean
up: still pending.

## Clean up

At the end of the session:

```sh
kubectl delete -f k8s/session-04/
```

That deletes the claim too, and with it Db's data.
