# Session 3: all of Clusterboard in Kubernetes

Session 2 ended with API alone on the cluster, reachable only by a port-forward
to one pod. This session puts all four components there, each a Deployment,
configured by a ConfigMap and a Secret, with Db's data on a
PersistentVolumeClaim and Kubernetes Services joining them. You watch the node
column, one value all through Session 1, show three. Then you take Db's node
away, and find out what your storage really decided.

These are goals, not a timetable. Do them in the order below. If you fall
behind, jump to the heading the instructor names. By the end, each should be
true of you.

## Before you start

- Your kubeconfig, as in Session 2, already on your Student VM, and
  `kubectl version` answers.
- `task hooks`, so the gitleaks hook is installed. This session writes Db's
  password into `k8s/session-03/secret.yaml`. The hook refuses a commit that
  contains it. Leave that file modified, and do not commit it.
- Your v1.0.0 images on Docker Hub, or the fallback repository,
  `platform1298/k8s-workshop`.
- Your homework 2 mapping table, with its predictions marked.
- Your Session 2 Deployment, running or gone: Session 3's API is also `api`, so
  applying it updates Session 2's rather than adding a second.
- Your clone up to date: `git pull --ff-only` in `~/k8s-workshop-v2`. The
  instructor may have corrected something since you cloned.
- Run commands from the root of this repo.

## Goals

### Diagnose a failure you did not cause

- The instructor has broken your Session 2 Deployment, API alone (putting one
  back first if you deleted it), and nobody will tell you how.
- Climb the [diagnostic ladder](../../docs/diagnostic-ladder.md) from the first
  rung, and log three lines: symptom, diagnosis, fix.
- Expect a new pod that is not working. Whether the old one remains depends on
  what broke: once you know, say why.
- Fix it with `kubectl rollout undo` or `kubectl edit` until
  `kubectl rollout status deployment/api` finishes. This session's `api.yaml`
  replaces it anyway: the fix proves the diagnosis.

### Check what API alone was missing against this directory

- Say what API alone was missing: the other components, their configuration,
  storage for Db's data that outlives its pod, and stable names to find each
  other by.
- Match each file in "What this directory contains" in
  [k8s/session-03/README.md](../../k8s/session-03/README.md) to that list.
- Diff Session 2's API against this one, and name every change ("What changed
  from Session 2" in the README lists them):

  ```sh
  diff k8s/session-02/api.yaml k8s/session-03/api.yaml
  ```

### Fill in the manifest skeletons

In the session you fill one file: `k8s/session-03/api.yaml`. That is the
Deployment you scale, probe, and roll, and the api Kubernetes Service that
finds it. Homework 3 is where you fill every other gap, from the blank
skeletons, with no one loading them for you.

A Deployment whose selector is empty is refused, so the instructor cannot hand
you one in that state. A Kubernetes Service whose selector is empty is
created, and sends its traffic nowhere. That is the one the instructor can
hand you.

- Apply the directory once with its gaps open, and read the refusal. Every
  Deployment is refused:

  ```
  Deployment.apps "api" is invalid: [spec.selector: Invalid value: {}: empty selector is invalid for deployment, spec.template.spec.containers[0].image: Required value]
  ```

  The ConfigMap, the Secret, the claim, and the three Kubernetes Services are
  accepted. Explain why: a Kubernetes Service whose selector misses is created,
  and quietly sends its traffic nowhere.
- Put a password in `k8s/session-03/secret.yaml`, and apply that file alone:

  ```sh
  kubectl apply -f k8s/session-03/secret.yaml
  ```

  Keep it out of git: `git status` shows it modified; leave it that way. The
  hook `task hooks` installed refuses the commit if you forget.
- Fill `api.yaml`: replicas, image, the Deployment selector, both probes, and
  the api Kubernetes Service selector. Say why those selectors are yours to
  write: nothing checks that a Kubernetes Service's selector matches any pod.
- The instructor then loads Db, Web, Worker, the ConfigMap, the claim, and
  the db and web Kubernetes Services, already filled, including their
  Deployment selectors. The db and web Kubernetes Service selectors are left
  empty until you set them. Apply your `api.yaml` after that load. Setting a
  Kubernetes Service selector that was empty is the selector-mismatch lesson,
  on an object you did not have to build from nothing.
- Read what each empty selector does before you fix it. With web's, the
  dashboard does not load at all. With db's, API's replicas stay `0/1`, because
  their readiness asks Db, and the dashboard's calls to API get `502`. Either
  way, `kubectl describe service <name>` shows an empty `Endpoints` line. Set
  them in the cluster, `app: db` and `app: web`:

  ```sh
  kubectl edit service db
  kubectl edit service web
  ```

### Replace compose's configuration with a ConfigMap and a Secret

- Find each `environment:` entry in `app/compose.yaml` that moved into
  `k8s/session-03/configmap.yaml`: `PGHOST`, `PGDATABASE`, `PGUSER`, `API_URL`,
  and `WORKER_INTERVAL`.
- Say why they are held once, in the cluster: API, Worker, and Db all read
  `PGDATABASE` and `PGUSER`, and one copy cannot disagree with itself.
- Find where each Deployment reads them: `configMapKeyRef` for the ConfigMap,
  `secretKeyRef` for the Secret.
- Name the values compose had no `environment:` entry for: the password, from
  `app/.env`, now the Secret `db`; and `NODE_NAME`, one value under compose, now
  each pod's own node, from the Downward API.
- Show that a Secret is encoded, not encrypted ("A Secret is encoded, not
  encrypted" in the README), and say what does protect it: who may read it.

  ```sh
  kubectl get secret db -o jsonpath='{.data.password}' | base64 -d
  ```

### Apply it, and watch it come up without `depends_on`

- Watch the pods you applied `api.yaml` to, after the load ("Apply it" in
  the README):

  ```sh
  kubectl get pods -o wide --watch
  ```

  Do not apply the whole directory here. Your other files are still
  skeletons, and applying them over the instructor's load strips those objects
  back toward the skeletons: Web's Kubernetes Service, for one, loses its
  NodePort. Homework 3, with every file filled, applies the directory.

- Read the order things became ready in: Db pulled Postgres and started
  when the instructor loaded it, and Worker may have restarted while Db was
  starting. API's three replicas show `0/1` until each reaches Db, which they
  cannot until db's Kubernetes Service selects Db's pod.
- Explain why nothing waited: Kubernetes has no `depends_on`. Each component
  retries or is restarted until it works, and readiness holds traffic back
  until then.

### Watch the node column go from one node to several

This is the moment the whole workshop has been building towards. Stop and look.

- Open the dashboard ("Open the dashboard" in the README) and refresh. Under
  compose the node field named your Student VM every time; now it names more
  than one.
- Match each replica name and node on the dashboard to a row of
  `kubectl get pods -l app=api -o wide`.
- Say why the nodes differ: the spread constraint in `api.yaml` prefers a
  different node for each replica, by `kubernetes.io/hostname`.
- Say what this proves that Session 1's three containers could not: losing one
  machine leaves the others answering. Under compose, all three died with the
  Student VM.
- Say where each node name comes from: `NODE_NAME`, filled in by the Downward
  API from `spec.nodeName`. One image, told a different node by each pod.

### Find each component by name: ClusterIP and cluster DNS

- In `kubectl get service`, `api` and `db` are `ClusterIP`, reachable only from
  inside the cluster; `web` is `NodePort`.
- From inside Web, look `api` up by its full name, and ask it a question:

  ```sh
  kubectl exec deploy/web -- nslookup api.<your namespace>.svc.cluster.local.
  kubectl exec deploy/web -- wget -qO- http://api:8080/api/served-by
  ```

  The trailing dot means "exactly this name", as in Session 1.
- The address `nslookup` gives matches `CLUSTER-IP` in
  `kubectl get service api`. Under compose, `nslookup api.` returned one address
  per container; here cluster DNS returns one, and the Kubernetes Service picks
  a ready replica for each connection.
- Explain why a bare `api` works: every pod's `/etc/resolv.conf` searches its
  own namespace first, so your namespace does the job the compose network did.
  `kubectl exec deploy/web -- cat /etc/resolv.conf` shows the search list.
- Say why the ConfigMap names Kubernetes Services, never pod addresses: a pod's
  address changes each time it is replaced; the name does not.

### Reach the dashboard through a NodePort

- Read `8080:32063/TCP`, or yours, in `kubectl get service web`: a port
  Kubernetes picked from a range, open on every node, forwarded to wherever Web
  runs. Compare `ports: "8000:8080"` under compose: one port you chose, on one
  Student VM.
- Open it through a forward: target the NodePort, URL <http://localhost:18082>.
  [Browser access](../../docs/browser-access.md#nodeport) has the command.
- Say why the NodePort comes before an Ingress here: it shows exactly how
  traffic reaches a pod, with nothing in between. Session 4 adds the Ingress.

### Tell readiness from liveness

- Say the question each probe asks ("Readiness and liveness" in the README).
  **Readiness**: can you serve right now? A failing pod keeps running, but gets
  no traffic. **Liveness**: are you alive at all? A failing container is killed
  and restarted.
- Explain why API's readiness probe is `/healthz` but its liveness probe only a
  TCP check: `/healthz` asks Db, and restarting API cannot bring Db back.
- Take Db away, and watch:

  ```sh
  kubectl scale deployment db --replicas=0
  kubectl get pods --watch
  ```

  API's replicas go to `0/1`, still `Running`, with no restarts. Describe one by
  name, and find `Readiness probe failed: HTTP probe failed with statuscode: 503`
  under Events. The dashboard gets `502 Bad Gateway`, and
  `kubectl describe service api` shows empty `Endpoints`: the pods match, and
  none is ready.
- Bring Db back with `kubectl scale deployment db --replicas=1`: the hit count
  carries on, because Db's data is on the claim, not in the pod.
- Point API's readiness probe at `/health`, a path API does not serve, and
  apply `api.yaml` again. One new replica stays `0/1` with `statuscode: 404`,
  not `503`: API is fine; the question is wrong. Say why the old replicas still
  serve, then put the path back and apply again.
- Compare compose's `healthcheck:`: it marked a container unhealthy, and
  nothing took traffic away from it.

### Watch Worker, with no Kubernetes Service

- Say why Worker has no Kubernetes Service: it listens on nothing, which is
  also why compose gave it no `ports:`.
- Watch it tick with `kubectl logs deployment/worker --follow`, and match its
  lines to the dashboard's heartbeats.

### Find where Db's data lives

- Read `k8s/session-03/db.yaml`: a PersistentVolumeClaim, a ClusterIP
  Kubernetes Service, and a Deployment with `strategy: Recreate`, since two
  Postgres servers must never share one data directory.
- `kubectl get pvc db-data` shows `Bound`, on the `local-path` StorageClass.
- Name the three storage nouns: the **PersistentVolumeClaim** is Db's request,
  the **StorageClass** the policy that answered it, and the
  **PersistentVolume** the storage it made. You write the claim; the
  PersistentVolume belongs to the whole cluster, so you cannot even see it.
- Delete Db's pod; its replacement comes back with the hit count intact:

  ```sh
  kubectl delete pod -l app=db
  kubectl get pods -l app=db -o wide
  ```

- Do it again: the same node, every time. Find the node the claim names:

  ```sh
  kubectl get pvc db-data -o jsonpath='{.metadata.annotations.volume\.kubernetes\.io/selected-node}'
  ```

- Explain why: local-path keeps Db's data on the node where Db first ran, and
  pins the PersistentVolume there, so the scheduler puts Db back beside it.

### Strand Db, and diagnose it

This is the **stranded-pvc** planted failure, and you cause it yourself. Nothing
is buggy in Kubernetes or your manifests: it is what your storage decided, and
every production question about storage starts here.

- Pretend Db's node is being drained, or has died, by telling Db to run only on
  another node ("Db, and where its data lives" in the README). Pick one from
  `kubectl get pods -o wide` that the claim does not name:

  ```sh
  kubectl patch deployment db -p '{"spec":{"template":{"spec":{"nodeSelector":{"kubernetes.io/hostname":"<another node>"}}}}}'
  kubectl get pods -l app=db --watch
  ```

- The symptom: the dashboard loads, and its calls to API fail. Climb the
  [diagnostic ladder](../../docs/diagnostic-ladder.md) with the output below.
  This pass is a worked example. Session 4's rounds will not show the resolving line.
  - **get**: `kubectl get pods -o wide`. Db's new pod is `Pending`, with no
    node; API's replicas are `Running` and `0/1`. Which came first? API's
    readiness probe asks Db, so API's `0/1` is a symptom; the first domino is
    the pod with no node.
  - **describe**: `kubectl describe pod -l app=db`, which now matches one pod.
    Read its Events from the bottom:

    ```
    0/5 nodes are available: 1 node(s) didn't match PersistentVolume's node affinity, 4 node(s) didn't match Pod's node affinity/selector. preemption: 0/5 nodes are available: 5 Preemption is not helpful for scheduling.
    ```

    The PersistentVolume rules out one node: the data is not there. The pod
    rules out the other four: you told it not to go there. No node satisfies
    both.
  - **get**, again, on the claim: `kubectl get pvc db-data` is still `Bound`,
    naming the old node. The claim is not broken.
  - **events**: `kubectl events --types=Warning` lists the scheduler's
    `FailedScheduling` for Db among API's readiness failures, but not which
    came first; the pod with no node does.
- Resolved on the **describe** rung: the scheduler's message is the whole
  diagnosis.
- Undo the pretence, and watch Db come back on its node, hit count and all:

  ```sh
  kubectl rollout undo deployment/db
  ```

- Watch the instructor show it from the other side: a node really taken out of
  use, your Db pod deleted, and its replacement with nowhere to go:

  ```
  0/5 nodes are available: 1 node(s) were unschedulable, 4 node(s) didn't match PersistentVolume's node affinity. preemption: 0/5 nodes are available: 5 Preemption is not helpful for scheduling.
  ```

- Say what this means in production: with local-path storage, losing one node
  takes the database down until that node returns, and for good if its disk is
  lost.
- Read [ADR 0001](../../docs/adr/0001-local-path-storage-for-postgres.md), and
  say why the workshop chose this storage: a StorageClass looks like a line of
  configuration until you have watched what it decides.
- Leave with questions, not answers: where should Db's data live, so it can
  follow Db? Should Db be a Deployment, or on the cluster, at all? Homework 3
  starts on them.

### Hold the whole mapping in your head

- Read "Compose to Kubernetes" in the README beside your homework 2 table. Mark
  each prediction right or wrong, and say why the cluster differs for each
  wrong one.
- Say aloud the rows people most often get wrong: `depends_on`, which nothing
  replaces; `NODE_NAME`, from the Downward API, not a ConfigMap; the network,
  now your namespace; and Web's published port, now a port on every node.

### Start a list of what you would not run in production

- List every choice this session you would not make in production, and what
  you would do instead, such as where Db's data lives, how the password got
  into the cluster, and what happens when one node goes.
- Keep adding to it through Session 4; it becomes your production-readiness
  memo in homework 4.

## Planted failures in this session

Each comes from a step above; the README shows each exact output.

| Planted failure   | How you meet it                            | Symptom                                                            | Rung that resolves it             |
| ----------------- | ------------------------------------------ | ------------------------------------------------------------------ | --------------------------------- |
| config-key        | `secret.yaml` applied without its password | Every pod but Web's `CreateContainerConfigError`                   | describe                          |
| selector-mismatch | A Kubernetes Service's selector left out   | Empty `Endpoints`. web's: no dashboard. db's: API `0/1`, `502`     | describe (the Kubernetes Service) |
| not-ready         | Db scaled to zero                          | API `Running` but `0/1`, no restarts; the dashboard gets `502`     | describe (its Events)             |
| bad-probe         | API's readiness probe on `/health`         | One new API replica `0/1`, no restarts; the rollout stalls         | describe (its Events)             |
| stranded-pvc      | Db patched onto a node its data is not on  | Db `Pending`; API `0/1`; the dashboard's calls to API fail         | describe (its Events)             |

For each, log three lines: symptom, diagnosis, fix. **not-ready** means the
probe is right and the dependency is down: API's readiness asks Db, and Db is
gone. **bad-probe** means the probe itself is wrong. selector-mismatch and
both of those look the same from the browser. Follow the chain to the first
Kubernetes Service with an empty `Endpoints` line, and ask whether the pods it
should select are ready. Ready pods behind it is selector-mismatch; pods at
`0/1` is one of the other two, and the Events line tells not-ready (`503`) from
bad-probe (`404`). Session 4's rounds plant a bad probe that asks
the right path on the wrong port. The plant's name is still `readiness-path`.

## End on the problem Session 4 starts from

- Clusterboard runs across several nodes, and survives losing a pod. Say what
  nobody has decided yet:
  - how much of a node each component may use: every pod is `BestEffort`;
  - how to change the number of API replicas, and what happens to the file;
  - how to ship v2.0.0 while it serves, and how to take it back;
  - how anyone reaches it without being told a port number.
- Say what you would do if it broke and nobody told you what was broken. That
  is Session 4's troubleshooting rounds.

## Homework

[Homework 3](../homework/hw3.md): deploy all of Clusterboard again from the
skeletons, unaided; break it two ways and diagnose each with the ladder; and
research whether Db should be a StatefulSet.

## Words to get right

From [GLOSSARY.md](../../GLOSSARY.md): there is no bare "service". `api` in
`app/compose.yaml` is a compose service; `api` in `k8s/session-03/api.yaml` is a
Kubernetes Service, and so are `db` and `web`. New this session: **ConfigMap**,
**Secret**, **configuration**, **PersistentVolumeClaim**, **PersistentVolume**,
**StorageClass**, **Kubernetes Service**. In prose say "PersistentVolumeClaim"
or "claim"; `pvc` is for commands. A Deployment is an object; deploying is what
you did with it. The machines are nodes; the Student VM is not one of them.

## Supplement

Optional, on the k3s of Session 2's supplement: [Clusterboard's plumbing from
the node's side](../supplemental/index.html). All of Clusterboard runs on your
own VM, and you read from the node what this session could only tell you: Db's
data as a directory on the node's disk, a Kubernetes Service as rules kube-proxy
writes into the kernel, a NodePort as one more rule, cluster DNS answering `db`
with its ClusterIP, and a failed readiness probe emptying the rules. WSL and
Ubuntu tracks. Set up with the
[supplement setup guide](../../docs/supplement-setup.md), and open it with
`task supplement:open`.
