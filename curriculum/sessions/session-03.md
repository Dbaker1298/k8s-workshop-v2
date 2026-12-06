# Session 3: all of Clusterboard in Kubernetes

Session 2 ended with API alone on the cluster, reachable only by a port-forward
to one pod. This session puts all four components there, each a Deployment,
configured by a ConfigMap and a Secret, with Db's data on a
PersistentVolumeClaim and Kubernetes Services joining them. You watch three
replicas take turns, and see what one node cannot show you. Then you take Db's
node out of use, and find out what your storage really decided.

These are goals, not a timetable. Take them in the order below, at your own
pace: each builds on the one before. By the end, each should be true of you.

## Before you start

- Your kubeconfig and kubectl from setup: `kubectl version` answers.
- `task hooks`, so the gitleaks hook is installed. This session writes Db's
  password into `k8s/session-03/secret.yaml`. The hook refuses a commit that
  contains it. Leave that file modified, and do not commit it.
- Your v1.0.0 images on Docker Hub, or the fallback repository,
  `platform1298/k8s-workshop`.
- If your images are from before 6 December 2026, refresh API's. Its `/healthz`
  changed then, and this session's readiness lessons rely on it: without it, a
  probe times out where this session shows `503`. Your own images: pull the
  course into your clone, then build and push API again, as in Session 2. The
  fallback was republished; either way, have your node forget its old copy, so
  it pulls the new one:

  ```sh
  sudo k3s crictl rmi <repository>:api-v1.0.0 <repository>:api-v2.0.0
  ```

  `crictl` says `no such image` for a tag your node never pulled. That is fine.
- Your homework 2 mapping table, with its predictions marked.
- Your Session 2 Deployment, API alone, running. If you deleted it, fill in
  `k8s/session-02/api.yaml` again and apply it: the first goal breaks it.
- Your clone up to date, as in
  [Each time you come back](../../docs/setup.md#each-time-you-come-back).
- Run commands from the root of this repo.
- Stuck? Ask in the course's
  [Discussions](https://github.com/Dbaker1298/k8s-workshop-v2/discussions).

## Goals

### Diagnose a failure you did not cause

- Break your Session 2 Deployment, API alone, without looking at how:

  ```sh
  task break:warm-up
  ```

  It changes your Deployment one of two ways, at random, as the cluster's
  administrator, and says only that something is broken. Don't read
  `scripts/break.sh` first: the answer is in it.
- Climb the [diagnostic ladder](../../docs/diagnostic-ladder.md) from the first
  rung, and log three lines: symptom, diagnosis, fix.
- Expect a new pod that is not working. Whether the old one remains depends on
  what broke: once you know, say why.
- Fix it with `kubectl rollout undo` or `kubectl edit` until
  `kubectl rollout status deployment/api` finishes. Then check your diagnosis
  with `task break:answer`.
- Remove Session 2's API, so this session's starts fresh:

  ```sh
  kubectl delete -f k8s/session-02/
  ```

  Both are called `api`. Left running, Session 2's would be updated in place by
  this session's `api.yaml`, and its pods, which have no readiness probe, would
  answer for a while with no Db behind them.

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
finds it. `task session-3:load` loads the rest, already filled, from
`k8s/session-03-answers/`. Homework 3 is where you fill every other gap, from
the blank skeletons, with nothing loaded for you: leave the answers directory
until then.

A Deployment whose selector is empty is refused, so the load cannot hand you
one in that state. A Kubernetes Service whose selector is empty is created, and
sends its traffic nowhere. That is the one the load hands you.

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
- Load Db, Web, Worker, the ConfigMap, the claim, and the db and web
  Kubernetes Services, already filled, including their Deployment selectors:

  ```sh
  task session-3:load
  ```

  It uses the course's fallback images; `IMAGE_REPO=<your-docker-hub-user>/k8s-workshop task session-3:load`
  uses yours. The db and web Kubernetes Service selectors arrive empty, for you
  to set. Then apply your `api.yaml`. Setting a Kubernetes Service selector
  that was empty is the selector-mismatch lesson, on an object you did not have
  to build from nothing.
- Read what each empty selector does before you fix it. With web's, the
  dashboard does not load at all: nothing answers on its port. With db's,
  API's replicas stay `0/1`, because their readiness asks Db, and the
  dashboard's calls to API get `504 Gateway Time-out`. Either way,
  `kubectl describe service <name>` shows an empty `Endpoints` line. Set them
  in the cluster, `app: db` and `app: web`:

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
  skeletons, and applying them over the load strips those objects back toward
  the skeletons: Web's Kubernetes Service, for one, loses its NodePort.
  Homework 3, with every file filled, applies the directory.

- Read the order things became ready in: Db pulled Postgres and started
  when you loaded it, and Worker restarted while it could not reach Db. API's three replicas show `0/1` until each reaches Db, which they
  cannot until db's Kubernetes Service selects Db's pod.
- Explain why nothing waited: Kubernetes has no `depends_on`. Each component
  retries or is restarted until it works, and readiness holds traffic back
  until then.

### Watch three replicas take turns, on one node

- Open the dashboard ("Open the dashboard" in the README) and refresh. The
  replica name changes between three pod names: three replicas of API, each
  answering in turn. The node does not: it names your own VM every time.
- Match each replica name on the dashboard to a row of
  `kubectl get pods -l app=api -o wide`.
- Read the spread constraint in `api.yaml`: it prefers a different node for
  each replica, by `kubernetes.io/hostname`. With one node, `ScheduleAnyway`
  lets all three share it. On a cluster of several nodes, the node column
  would name three.
- Say what this cannot prove on one node: that losing a machine leaves the
  others answering. Under compose, all three containers died with your own VM;
  here, all three replicas would too. Say what it does prove: a replica that
  dies is replaced, and the Kubernetes Service keeps sending to the others.
- Say where the node name comes from: `NODE_NAME`, filled in by the Downward
  API from `spec.nodeName`. One image, told its node by each pod.

### Find each component by name: ClusterIP and cluster DNS

- In `kubectl get service`, `api` and `db` are `ClusterIP`, reachable only from
  inside the cluster; `web` is `NodePort`.
- From inside Web, look `api` up by its full name, and ask it a question:

  ```sh
  kubectl exec deploy/web -- nslookup api.alex.svc.cluster.local.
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

- Read `8080:30876/TCP`, or yours, in `kubectl get service web`: a port
  Kubernetes picked from a range, open on every node, sent on to wherever Web
  runs. Compare `ports: "8000:8080"` under compose: one port you chose, on one
  machine.
- Open it in your browser at that port, as
  [Open a page in your browser](../../docs/setup.md#open-a-page-in-your-browser)
  says for a NodePort.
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
  under Events. The dashboard's calls to API get `504 Gateway Time-out`, and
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

- It comes back on the same node, but on one node it could go nowhere else.
  Find the node the claim names:

  ```sh
  kubectl get pvc db-data -o jsonpath='{.metadata.annotations.volume\.kubernetes\.io/selected-node}'
  ```

- See the pin itself, on the PersistentVolume, as the cluster's administrator:

  ```sh
  kubectl --context admin get pv -o jsonpath='{.items[0].spec.nodeAffinity}'
  ```

  It requires `kubernetes.io/hostname` to be your node.
- Explain why: local-path keeps Db's data in a directory on the node where Db
  first ran, and pins the PersistentVolume there, so the scheduler may only put
  Db back beside it.

### Strand Db, and diagnose it

This is the **stranded-pvc** planted failure, and you cause it yourself. Nothing
is buggy in Kubernetes or your manifests: it is what your storage decided, and
every production question about storage starts here.

- Take Db's node out of use, as a drain does before maintenance, then delete
  Db's pod ("Db, and where its data lives" in the README):

  ```sh
  kubectl --context admin cordon <your node>
  kubectl delete pod -l app=db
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
    0/1 nodes are available: 1 node(s) were unschedulable. preemption: 0/1 nodes are available: 1 Preemption is not helpful for scheduling.
    ```

    Your one node is out of use, so nothing can run Db.
  - **get**, again, on the claim: `kubectl get pvc db-data` is still `Bound`,
    naming the same node. The claim is not broken.
  - **events**: `kubectl events --types=Warning` lists the scheduler's
    `FailedScheduling` for Db among API's readiness failures, but not which
    came first; the pod with no node does.
- Resolved on the **describe** rung: the scheduler's message is the whole
  diagnosis.
- Put the node back in use, and watch Db come back, hit count and all:

  ```sh
  kubectl --context admin uncordon <your node>
  ```

- Say what more nodes would change. On the course's first cluster, five nodes,
  the same steps left Db `Pending` with every other node ruled out by the
  PersistentVolume's pin:

  ```
  0/5 nodes are available: 1 node(s) were unschedulable, 4 node(s) didn't match PersistentVolume's node affinity. preemption: 0/5 nodes are available: 5 Preemption is not helpful for scheduling.
  ```

  Four healthy nodes, and Db could use none of them: its data was on the fifth.
- Say what this means in production: with local-path storage, losing one node
  takes the database down until that node returns, and for good if its disk is
  lost.
- Read [ADR 0001](../../docs/adr/0001-local-path-storage-for-postgres.md), and
  say why the course chose this storage: a StorageClass looks like a line of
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
  into the cluster, and what happens when the one node goes.
- Keep adding to it through Session 4; it becomes your production-readiness
  memo in homework 4.

## Planted failures in this session

Each comes from a step above; the README shows each exact output.

| Planted failure   | How you meet it                            | Symptom                                                            | Rung that resolves it             |
| ----------------- | ------------------------------------------ | ------------------------------------------------------------------ | --------------------------------- |
| config-key        | `secret.yaml` applied without its password | Every pod but Web's `CreateContainerConfigError`                   | describe                          |
| selector-mismatch | A Kubernetes Service's selector left out   | Empty `Endpoints`. web's: no dashboard. db's: API `0/1`, `504`     | describe (the Kubernetes Service) |
| not-ready         | Db scaled to zero                          | API `Running` but `0/1`, no restarts; the dashboard gets `504`     | describe (its Events)             |
| bad-probe         | API's readiness probe on `/health`         | One new API replica `0/1`, no restarts; the rollout stalls         | describe (its Events)             |
| stranded-pvc      | Db's node cordoned, and its pod deleted    | Db `Pending`; API `0/1`; the dashboard's calls to API fail         | describe (its Events)             |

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

- Clusterboard runs on the cluster, and survives losing a pod. Say what
  nobody has decided yet:
  - how much of a node each component may use: every pod is `BestEffort`;
  - how to change the number of API replicas, and what happens to the file;
  - how to ship v2.0.0 while it serves, and how to take it back;
  - how anyone reaches it without being told a port number.
- Say what you would do if it broke and nobody told you what was broken. That
  is Session 4's troubleshooting rounds.
- Clear your namespace, so Session 4 starts from empty, as everyone's does:

  ```sh
  task clear
  ```

  It deletes Clusterboard, Db's claim and data included, and keeps
  `student-token`, your access. Your manifests stay in your clone.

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
you did with it. The machines are nodes; your own VM is the only one.

## Supplement

Optional: [Clusterboard's plumbing from the node's side](../supplemental/index.html).
You read from the node what this session could only tell you: Db's data as a
directory on the node's disk, a Kubernetes Service as rules kube-proxy writes
into the kernel, a NodePort as one more rule, cluster DNS answering `db` with
its ClusterIP, and a failed readiness probe emptying the rules. Start with the
[supplement setup guide](../../docs/supplement-setup.md), and open it with
`task supplement:open`.
