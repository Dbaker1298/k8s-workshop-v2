# The question bank

Thirty questions an interviewer is likely to ask about this project:
**D1 to D13** on how the dev environment works, and **P1 to P17** on running it
in production. Each has four parts:

- **The question**, as an interviewer would ask it.
- **A model answer**: for D1 to D13, the points a strong answer makes, in your
  words. For P1 to P17 it is in a file of its own, read after the memo, so it
  cannot be recited first.
- **A weak answer**, so you can hear the difference in your own.
- **The follow-up**, which tests whether you understood the first answer or only
  memorised it. Prepare it as carefully as the question.

The homework cites these tags, `D1` to `P17`, to say which questions it prepares
you for. Tags never change: a new question gets the next free number. **Source**
lines name where in this repo the answer comes from.

The production half is larger on purpose: a dev environment invites "how would you
make this production ready?" Several of those questions start from something that
went wrong in the course, some of it on purpose. Say what went wrong, why, and
what you would do instead: "we chose this, it failed like this, and in production
I would do that" sounds like someone who has run it.

Your production-readiness memo (homework 4) is that half in your own words.
P1 to P17 keep the question, the weak answer, and the follow-up here. The model
answers are in [production-answers.md](production-answers.md): open it once the
memo is written, compare, and do not rewrite the memo.

## Dev-environment mechanics

### D1. Walk me through one of your Dockerfiles.

**Model answer.** Take API's: two stages, build and final. Top to bottom:

1. **Start from a Go image, pinned by digest.** Every build gets the same
   toolchain.
2. **Copy `go.mod` and `go.sum`, and download the dependencies, before any
   source.** Docker caches each layer, so a source edit reuses the dependency
   layer and rebuilds in seconds.
3. **Build with cgo off.** cgo lets Go call C code. Without it the binary is
   static: it needs no system C library at runtime.
4. **Stamp the version in at build time.** `-ldflags "-X main.version=..."`
   replaces the source's `version = "dev"` from a build argument. The same code
   builds as v1.0.0 or v2.0.0, and no configuration can change it later, so the
   dashboard's version always matches the running image.
5. **Final stage: `FROM scratch`, with only the binary copied in.** No shell, no
   package manager. That works only because the binary is static.
6. **Run as user 65532, not root.**

The build stage cross-compiles, so one machine builds images for amd64 and
arm64 nodes alike, without emulation.

**A weak answer.** "It's FROM golang, COPY . ., RUN go build, and then CMD to run
it."

**The follow-up.** "Your image has no shell. How do you debug a running
container?" A good answer: you rarely need to go inside. Logs, `describe`, and
events answer most questions; beyond that, bring a debugging tool in from outside
rather than baking one into every image. Know that `kubectl exec deploy/api -- sh`
fails here, and why.

**Source:** `app/api/Dockerfile`, `app/worker/Dockerfile`.

### D2. How did you keep your images small and your builds fast?

**Model answer.** Three things. Multi-stage builds: the Go toolchain and Node stay
in the build stages, so API and Worker ship as one binary on `scratch`, and Web as
nginx plus static files. Layer order: dependencies install before the source is
copied, so a source change reuses the cached dependency layer. And
`.dockerignore`: the Go images let in only `go.mod`, `go.sum`, and the `.go`
files, tests excluded, so unrelated edits keep the cache. Then give your homework
1 numbers, single-stage against multi-stage.

**A weak answer.** "I used Alpine because it's small."

**The follow-up.** "Why does a smaller image matter, beyond disk space?" A good
answer: pull time on a node that has never pulled it, and attack surface: every
package is one a scanner can flag and an attacker can use.

**Source:** the three Dockerfiles, `app/*/.dockerignore`, homework 1.

### D3. Why are there two Go components instead of one?

**Model answer.** They have different jobs and scale differently. API answers
requests: stateless, behind a Kubernetes Service, and scaled to three and five
replicas. Worker listens on nothing; on a timer, each tick counts the last
minute's hits and writes a heartbeat to Db. Split, scaling API does not multiply
Worker's work, a Worker crash does not take requests down, and each rolls out on
its own. Worker also teaches a component you cannot curl: with no Kubernetes
Service, you see it only through its logs and heartbeats.

**A weak answer.** "Microservices are best practice."

**The follow-up.** "How do you know Worker is healthy if it has no endpoint?" A
good answer: its logs, one line a tick, and its heartbeats, which API passes on to
the dashboard. In production, alert when the newest heartbeat is too old (see
P12).

**Source:** `app/worker/main.go`, `app/api/router.go`, `k8s/session-03/README.md`.

### D4. How does the frontend find the API?

**Model answer.** The browser never talks to API directly. It loads the dashboard
from Web and calls `/api/...` on the same origin; Web's nginx forwards `/api/` to
`API_URL`, which is `http://api:8080` in both compose and Kubernetes. Under
compose, `api` is a compose service name, answered by Docker's DNS on the compose
network. Under Kubernetes it is the ClusterIP Kubernetes Service `api`, answered
by cluster DNS. One catch: nginx does its own DNS lookups and ignores search
domains, so a bare `api` does not resolve in a pod. A startup script in Web's
image adds the namespace's domain, so one image works in both places. nginx also
re-resolves API every few seconds, so it finds scaled or replaced API containers
without a Web restart.

**A weak answer.** "The frontend has the API's IP address."

**The follow-up.** "What changed when you added the Ingress?" A good answer:
Traefik sends `/api` straight to the `api` Kubernetes Service, bypassing Web's
nginx, and `/` to Web. The longest matching path wins.

**Source:** `app/web/nginx/`, `app/compose.yaml`, `k8s/session-03/configmap.yaml`,
`k8s/session-04/ingress.yaml`.

### D5. How did the compose file map onto Kubernetes objects?

**Model answer.** Each compose service became a Deployment, and `--scale api=3`
became `replicas: 3`. Non-secret `environment:` entries became a ConfigMap, the Db
password a Secret, and the named volume a PersistentVolumeClaim. Compose service
names, answered by Docker's DNS, became ClusterIP Kubernetes Services, answered by
cluster DNS. Web's published port became a NodePort Kubernetes Service, open on
every node. The healthcheck became readiness and liveness probes. `depends_on` has
no counterpart: components retry or get restarted, and readiness holds traffic
back until they are ready. And `NODE_NAME` has no true compose original:
`app/.env` gave one value for everything, while on the cluster each pod gets its
own node's name from the Downward API.

**A weak answer.** "I used Kompose to convert it."

**The follow-up.** "`restart: unless-stopped` and a Deployment both bring a
container back. What is the difference?" A good answer: Docker restarts a
container on the same host. A Deployment's controller replaces a missing pod with
a new one, with a new name, on any node, even if the old node is gone.

**Source:** the table in `k8s/session-03/README.md`, homework 2.

### D6. How did your data survive a restart?

**Model answer.** Under compose, Postgres writes to the named volume `db-data` on
my own VM, which outlives the container: `docker compose down` then `up`
keeps the hit count, and only `down --volumes` loses it. On the cluster, Db mounts
a PersistentVolumeClaim, which the local-path StorageClass satisfied with a
directory on the node where Db first ran. A deleted Db pod comes back with the
same hit count, but always on that node, because the PersistentVolume is pinned to
it. That is what storage is under local-path.

**A weak answer.** "Kubernetes persists the data automatically."

**The follow-up.** "So what happens if that node dies?" That is P1.

**Source:** `app/compose.yaml`, `k8s/session-03/db.yaml`,
`k8s/session-03/README.md`.

### D7. How does each replica know which pod and node it is?

**Model answer.** API reads `REPLICA_NAME` and `NODE_NAME` from its environment.
On the cluster the Deployment fills them in from the Downward API: the pod's
`metadata.name` and its `spec.nodeName`. The version is not configuration: it is
stamped into the binary at build time, so one image always reports one version.
Under compose the replica name falls back to the hostname, the container ID, and
`NODE_NAME` is my VM's hostname from `app/.env`. Both places return the same
three fields; only the values change, from containers on one machine to pods
that could be on any node. That change is the project's whole point.

**A weak answer.** "It calls the Kubernetes API to look itself up."

**The follow-up.** "Why not let the pod query the Kubernetes API for that?" A good
answer: it would need a ServiceAccount with read permissions, a client library,
and a network call at startup, to learn what the kubelet injects for free. Give a
pod the least access that does the job.

**Source:** `app/api/main.go`, `k8s/session-03/api.yaml`.

### D8. What is the difference between a readiness probe and a liveness probe?

**Model answer.** Readiness asks whether the container can serve right now. If
not, the pod keeps running but the Kubernetes Service stops sending it traffic.
Liveness asks whether the container is alive at all. If not, the container is
killed and restarted. API's `/healthz` checks Db, so it is API's readiness probe:
with Db scaled to zero, all three API replicas went `0/1` and stayed `Running`,
with no restarts. API's liveness probe is only a TCP check on its port. Were it
`/healthz`, losing Db would restart every API replica over and over, and
restarting API cannot bring Db back.

**A weak answer.** "They're basically the same. They both check the app is up."

**The follow-up.** "When would you add a startup probe?" A good answer: for a
slow-starting container, so liveness does not kill it before it is up. API starts
in under a second, so it needs none.

**Source:** `k8s/session-03/api.yaml`, the readiness section of
`k8s/session-03/README.md`.

### D9. A pod will not start. What do you do?

**Model answer.** Climb the diagnostic ladder in order, `get`, `describe`, `logs`,
`logs --previous`, `events`, `exec`, stopping at the rung that explains it. `get`
gives the state, and the state picks the next rung. `describe`'s events explain
`ImagePullBackOff` and `Pending`: a tag that does not exist, or no node that can
fit the pod. The logs explain `CrashLoopBackOff`. Then give a real one. In Session
2, API crash-looped, and `kubectl logs` said `NODE_NAME is not set`. I had left
`NODE_NAME` out of the Deployment; the cluster accepted it, and API refuses to
start without it.

**A weak answer.** "I'd delete the pod and see if it comes back," or "I'd google
the error."

**The follow-up.** "Describe says nothing useful and the logs are empty. Now
what?" A good answer: events for the whole namespace, not only the pod's. Then
`logs --previous` for the run before, and the exit code in `describe`'s
`Last State`. Exit code 137 means the container was killed, perhaps for running
out of memory.

**Source:** `docs/diagnostic-ladder.md`, `k8s/session-02/README.md`, your homework
3 diagnostic log.

### D10. Every pod is Running, but your application does not work. How do you find out why?

**Model answer.** A Kubernetes Service sends traffic only to pods that match its
selector and are ready, so it can have nowhere to send traffic for two reasons,
which look the same from the browser. I start with `kubectl describe service`. If
`Endpoints` is empty, I check which half failed. Pods at `0/1` match but are not
ready: `describe pod` shows the readiness probe, and its events say what it got
back. They stay `Running`, because failing readiness never restarts anything. Pods
at `1/1` with still no endpoints mean the selector matches no pod: I compare it
with `get pods --show-labels`, and run `get pods -l` with the exact selector.
Nothing checks that a selector matches anything; the Kubernetes Service is created
and quietly sends nowhere. One trap: `get endpointslices` lists not-ready pods
too, so traffic seems to have somewhere to go. Describe the slices to see
`Ready: false`.

**A weak answer.** "If the pods are Running, it must be the network," or "I'd
restart everything."

**The follow-up.** "Which labels on a pod have to match, and can the pod have
extra ones?" A good answer: every key and value in the selector must be on the
pod, spelled exactly the same. The pod may have more labels, never fewer. And a
Deployment's own `selector` must match its pod template, or the API server rejects
the Deployment. A Kubernetes Service's selector gets no such check.

**Source:** "Running, and nothing answers" in `docs/diagnostic-ladder.md`, the
readiness and selector steps in `k8s/session-03/README.md`.

### D11. How did you update your application without downtime, and how did you roll back?

**Model answer.** `kubectl set image` on API's Deployment, to `api-v2.0.0`. A
Deployment updates by creating a new ReplicaSet for the new pod template, scaling
it up and the old one down. With `maxSurge: 1` and `maxUnavailable: 0`, it started
one new replica, waited for it to be ready plus the ten seconds of
`minReadySeconds`, then stopped one old one. Three replicas served throughout, and
the dashboard flipped between purple and olive while both versions answered.
`kubectl rollout undo` scaled the old ReplicaSet back up. That works only because
`api-v1.0.0` still exists and still means what it did. Had both versions been
pushed as `latest`, the old pod template would say `latest` too, now meaning
v2.0.0, and undo would bring back the same new image.

**A weak answer.** "I deleted the pods and they came back with the new image."

**The follow-up.** "You ran `set image` by hand. What does your manifest say now?"
A good answer: still v1.0.0, so the next `kubectl apply` would quietly roll the
update back. At work the tag changes in the file, in git, and applying the file is
the rollout (see P13). Also expect "Was it really zero downtime?" (see P15).

**Source:** `k8s/session-04/api.yaml`, `k8s/session-04/README.md`,
`docs/images.md`, homework 4.

### D12. How did you expose your application, and why that way?

**Model answer.** In layers. Inside the namespace, ClusterIP Kubernetes Services:
Web reaches API, and API reaches Db, by name, and none is reachable from outside.
Then a NodePort Kubernetes Service on Web, which opens one port on every node and
forwards it to Web's pods, wherever they run. It is the simplest way in, and shows
exactly how traffic reaches a pod. Then an Ingress: Traefik, which k3s bundles,
listens on port 80 and routes by host and path, `/api` to API and `/` to Web, so
every app on the cluster can share one port. We also created a LoadBalancer
Kubernetes Service, which stayed `<pending>`: that is P8.

**A weak answer.** "I used NodePort because that's how you expose things."

**The follow-up.** "Why did your Ingress need a host name at all?" A good
answer: one Traefik reads every Ingress in the cluster, so on a shared cluster two
rules for the same host and `/` collide, and a rule with no host takes every
host. The host was the namespace under `localhost`: the browser sends any
`*.localhost` name to the machine it runs on, and Traefik only reads the name.

**Source:** `k8s/session-03/web.yaml`, `k8s/session-04/ingress.yaml`,
`k8s/session-04/README.md`.

### D13. Your cluster has no Docker on it. How does it run images you built with Docker?

**Model answer.** A Docker-built image is not Docker-only: it is an OCI image, a
standard format any compliant runtime can pull and run. On each node the kubelet
has the runtime pull images and run containers through the container runtime
interface, the contract Kubernetes defines for talking to whichever runtime a node
has. On k3s that runtime is containerd, its own, beside Docker's on the same VM.
Docker Engine itself runs containers through containerd, so in a sense the same
runtime ran Clusterboard under compose and on the cluster. Kubernetes once talked to Docker directly through
dockershim, an adapter built into the kubelet, because Docker predated the
container runtime interface and never implemented it. Kubernetes removed
dockershim in 1.24, in 2022. For building images with Docker, nothing changed; for
anything on a node that used the Docker socket, everything did. You can see it:
`kubectl describe pod` shows a Container ID beginning `containerd://`, and an
Image ID that is the image's digest.

**A weak answer.** "Kubernetes runs Docker containers," or "the images get
converted."

**The follow-up.** "You are on a node and need to see its containers. There is no
`docker ps`. What do you use?" A good answer: `crictl`, which speaks the container
runtime interface to whatever runtime the node has: `crictl ps`, `crictl logs`,
`crictl images`. Or containerd's own `ctr`, knowing that Kubernetes' containers
are in the containerd namespace `k8s.io`, containerd's own grouping, not a
Kubernetes namespace. On my own cluster I could check: `sudo k3s crictl ps`. At
work you rarely have a shell on a node, so kubectl is the way in, as it should
be.

**Source:** `docs/cluster.md`, "Cluster anatomy" in
`curriculum/sessions/session-02.md`, homework 2.

## Production hardening

### P1. Your database got stranded on one node. What went wrong, and what would you do instead?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Use a StatefulSet," as if that moved the data. A StatefulSet
on the same StorageClass is stranded the same way.

**The follow-up.** "Network storage can move between nodes. Is that enough?" A
good answer: it survives node loss, but not zone loss or corruption. Block storage
is usually `ReadWriteOnce`, so failover waits for the old node to release the
volume. And you still need backups (see P3).

**Source:** `docs/adr/0001-local-path-storage-for-postgres.md`, the Db section of
`k8s/session-03/README.md`.

### P2. Should a database run in Kubernetes at all?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Never run databases in Kubernetes," or "Kubernetes handles
it."

**The follow-up.** "What does a StatefulSet give you that a Deployment does not?"
A good answer: stable pod names and network identities, a claim per replica from
`volumeClaimTemplates`, and ordered start and stop. Not replication: Postgres must
still be configured to replicate, which is what an operator does.

**Source:** homework 3's StatefulSet research, ADR 0001's considered options.

### P3. How would you back up this database?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "The PersistentVolume is the backup," or "I'd snapshot the
disk."

**The follow-up.** "When did you last test a restore, and how long did it take?"
No good answer leaves out testing the restore.

**Source:** `docs/adr/0001-local-path-storage-for-postgres.md`, the Db section of
`k8s/session-03/README.md`.

### P4. How would you manage secrets in production?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Secrets are secure because they're base64-encoded."

**The follow-up.** "Who in your namespace could read that password?" A good
answer: anyone with a role allowing `get` on Secrets there, including the `edit`
role we had, and anyone who can create a pod there, since a pod can mount any
Secret in its namespace. RBAC on Secrets is only as tight as RBAC on pods.

**Source:** "A Secret is encoded, not encrypted" in `k8s/session-03/README.md`,
`k8s/session-04/secret.yaml`.

### P5. How would you secure the images and the containers that run them?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Use official images, they're secure."

**The follow-up.** "A scan finds a critical CVE in your base image. What do you
do, and how fast?" A good answer: find out whether it is reachable in your use,
rebuild on a patched base, and roll out through the normal pipeline. Automated
base-image updates, as Dependabot does for this repo, make that routine, not an
emergency.

**Source:** `app/*/Dockerfile`, `docs/images.md`, `docs/cluster.md`.

### P6. How would you set resources in production?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Set limits really high so nothing gets killed."

**The follow-up.** "A pod requests more than any node has. What happens?" A good
answer: it stays `Pending` forever, with `Insufficient memory` in its events. In a
rolling update the old pod keeps running, since it stops only once its replacement
is ready.

**Source:** `k8s/session-04/*.yaml`, the requests and limits sections of
`k8s/session-04/README.md`.

### P7. You scaled API by hand. How would it scale in production?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Set replicas to 10 to be safe."

**The follow-up.** "API is waiting on Db, not CPU. Will CPU-based autoscaling
help?" A good answer: no. More API replicas just add connections to a bottleneck.
Scale on a metric that reflects the real limit, such as request latency or queue
depth, and look at Db.

**Source:** "Scale API" in `k8s/session-04/README.md`, `k8s/session-04/api.yaml`.

### P8. Your LoadBalancer Kubernetes Service sat in `<pending>`. What went wrong, and what would you do instead?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "It was broken, so I used NodePort instead."

**The follow-up.** "Why not just expose every app with a NodePort?" A good answer:
node ports are in a high, fixed range, open on every node, and one per Kubernetes
Service. Clients would need node addresses, which change, and get no TLS or
routing by host. That is what an Ingress, or the Gateway API, is for.

**Source:** "A LoadBalancer that never arrives" in `k8s/session-04/README.md`.

### P9. How would you handle TLS and certificates?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Buy a certificate and put it on the server."

**The follow-up.** "A certificate expired in production last night. How do you
make sure it never happens again?" A good answer: automated renewal well before
expiry, and alerts on certificates close to expiring, because automation fails
silently: a DNS or firewall change can break an ACME challenge.

**Source:** the note on TLS under "Route by path with an Ingress" in
`k8s/session-04/README.md`.

### P10. Your cluster has one control plane node. What happens when it fails, and what would you change?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Kubernetes is self-healing, so it's fine."

**The follow-up.** "Why not two control plane nodes?" A good answer: etcd needs a
majority, and a majority of two is two, so losing either one stops it. Two nodes
are less available than one, with twice the hardware.

**Source:** `docs/cluster.md`.

### P11. What stops one pod from talking to another, and what would you add?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Namespaces isolate them."

**The follow-up.** "You applied a default deny and now nothing resolves any names.
Why?" A good answer: an egress default deny also blocks DNS. Allow egress to the
cluster DNS pods on port 53, UDP and TCP.

**Source:** the manifests under `k8s/`, none of which is a NetworkPolicy, and
`docs/cluster.md`.

### P12. How would you know something was wrong before users told you?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "I'd check the logs if something broke."

**The follow-up.** "What would you alert on for Worker, which has no endpoint?" A
good answer: the newest heartbeat's age, measured by something other than Worker.
A component reporting on its own health cannot report that it has stopped.

**Source:** `docs/diagnostic-ladder.md`, `app/worker/main.go`, your homework 3
diagnostic log.

### P13. How would code get from a commit to the cluster?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Jenkins runs kubectl apply."

**The follow-up.** "Someone ran `kubectl scale` by hand during an incident. What
happens?" A good answer: the GitOps controller sees the drift and reverts it,
unless the field is left to something else, as replicas are to an autoscaler. The
fix belongs in git, so incidents end with a commit.

**Source:** the notes on `kubectl scale` and `set image` in
`k8s/session-04/README.md`, `.github/workflows/ci.yml`, homework 4's rollout from
the file.

### P14. How would you upgrade the cluster, or take a node down for maintenance, without an outage?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Upgrade all the nodes at once during a maintenance window."

**The follow-up.** "A drain is stuck. Why, and what do you do?" A good answer: a
PodDisruptionBudget that cannot be met, often a single-replica one, or a pod with
local storage. Fix the budget or the placement. Do not force the drain without
knowing what it will take down.

**Source:** `k8s/session-04/api.yaml`'s topology spread constraint, ADR 0001.

### P15. During your rolling update, a request failed with a 502. Why, and how would you make it zero-downtime?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Rolling updates are zero-downtime by default."

**The follow-up.** "Why does API's graceful shutdown alone not fix it?" A good
answer: API can finish the requests it has, but cannot stop new ones arriving.
That depends on when the rest of the cluster stops sending them, which the
`preStop` delay covers.

**Source:** "Roll out v2.0.0" in `k8s/session-04/README.md`, `app/api/main.go`,
the failed requests homework 4 counts.

### P16. Your cluster is one machine. What would a production cluster need to keep running through failures?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Kubernetes is self-healing, so it handles failures," or "add
more nodes."

**The follow-up.** "Your three control plane nodes and all your workers are in
one zone. What takes the cluster down?" A good answer: losing that zone, or
anything the zone shares, such as its power or network. Spread the control plane
across three zones, so losing one keeps a majority, and the workers too, with
room in the others for the pods that move.

**Source:** `docs/cluster.md`, the stranded Db in `k8s/session-03/README.md`,
"What the course leaves out" in `README.md`.

### P17. How would you harden the cluster itself? Have you worked to the CIS Benchmark or a STIG?

**Model answer.** In [production-answers.md](production-answers.md), kept apart
so homework 4's memo is yours: open it after the memo. Prepare the question, the
weak answer, and the follow-up before then.

**A weak answer.** "Kubernetes is secure by default," or "we ran a scanner once
and it passed."

**The follow-up.** "A benchmark check fails, and fixing it breaks a workload.
What do you do?" A good answer: not skip it quietly. Fix the workload if you can;
if not, record an exception: the check, the risk, who accepted it, and the
control that makes up for it, and review it on a schedule. Auditors expect
exceptions; they do not accept undocumented ones.

**Source:** `cluster/k3s-config.yaml`, which changes no security setting from
k3s's defaults; `curriculum/sessions/session-2-rbac.yaml`, the namespace's Pod
Security `baseline` and scoped role, which are controls but not a benchmark;
`docs/cluster.md`; "What the course leaves out" in `README.md`.
