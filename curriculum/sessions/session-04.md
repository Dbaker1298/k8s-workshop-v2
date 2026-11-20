# Session 4: operate it

Session 3 put Clusterboard on the cluster. This session runs it: sizing each
component, scaling API, shipping v2.0.0 while it serves and taking it back, and
reaching it without a port. Then it breaks, unannounced, and you find out why
with the ladder alone. It ends like an interview: the architecture from memory,
and an argument over whether it is production ready.

These are goals, not a timetable. Do them in the order below. If you fall
behind, jump to the heading the instructor names. By the end, each should be
true of you.

## Before you start

- Session 3's directory still applied, if you can: this session updates it in
  place, and Db keeps its data. This directory also works alone.
- Your images at v1.0.0 and v2.0.0 on Docker Hub, from homework 2, or the
  workshop's fallback repository, `platform1298/k8s-workshop`.
- Your homework 3 diagnostic log, and your Session 3 list of what you would not
  run in production.
- Your kubeconfig and kubectl, both already on your Student VM.
- Your clone up to date: `git pull --ff-only` in `~/k8s-workshop-v2`. The
  instructor may have corrected something since you cloned.
- Commands below run from the root of this repo.

## Goals

### Diagnose a failure you did not cause

- The instructor broke one component of your Session 3 Clusterboard, and
  will not say which, or how. An empty namespace got a broken Clusterboard.
- Climb the [diagnostic ladder](../../docs/diagnostic-ladder.md) from the first
  rung, and log the symptom, diagnosis, and fix.
- Open the dashboard through a fresh
  [NodePort forward](../../docs/browser-access.md#nodeport), at `http://localhost:18082`.
- The dashboard may look fine: old pods can keep serving while their
  replacements fail. Start from `kubectl get pods` anyway.
- Fix it with `kubectl rollout undo` or `kubectl edit`, until
  `kubectl rollout status` finishes for every Deployment, and the dashboard shows
  served-by, a climbing hit count, and new heartbeats.

### Say how much of a node each component may use

- First ask Session 3's pods for their quality of service class ("Apply it"
  in [k8s/session-04/README.md](../../k8s/session-04/README.md)):

  ```sh
  kubectl get pods -o custom-columns=NAME:.metadata.name,QOS:.status.qosClass
  ```

  Every one is `BestEffort`: Session 3 said nothing about resources.
- Fill in "Fill in the TODOs", apply the directory, and ask again. Db is now
  `Guaranteed`, and API, Web, and Worker `Burstable`.
- Explain why every pod was replaced: a change to `resources:` changes the pod
  template. Say why Db stopped before its replacement started, and API never
  stopped all at once: `Recreate` against a rolling update.
- Say what a **request** is (what the scheduler reserves for a container on a
  node) and what a **limit** is (the most it may use).
- From "Requests, limits, and quality of service", say which class a node
  short of memory evicts first, which never, and why Db is `Guaranteed`.
- Compare `kubectl top pods` with what each pod requested.

### Watch a limit kill Web

The **oom-kill** planted failure, caused by you. Warn the room first: the
dashboard goes for a few seconds.

- Read Web's memory limit where the kernel enforces it ("A limit at work" in
  the README): `kubectl exec deploy/web -- cat /sys/fs/cgroup/memory.max`
  prints `67108864`, 64Mi in bytes.
- Run something in Web that wants 100MB:

  ```sh
  kubectl exec deploy/web -- sh -c 'head -c 100m /dev/zero | tail'
  ```

  It prints `command terminated with exit code 137`.
- Climb the ladder: **get** shows Web's `RESTARTS` at 1; **describe** shows
  `Last State: Terminated`, `Reason: OOMKilled`, `Exit Code: 137`.
- Resolved on **describe**, in `Last State`. 137 is 128 plus 9, the kill
  signal. nginx died too: a container's processes all go together.
- A container at its CPU limit is held back, not killed.

### Ask for more than any node has

The **pending-request** planted failure, caused by you. It has no Session 1
version: Docker has no scheduler to refuse a container.

- Ask for 16Gi for Worker on 8GB nodes ("A request no node can meet" in the
  README):

  ```sh
  kubectl set resources deployment worker --requests=memory=16Gi --limits=memory=16Gi
  kubectl get pods -l app=worker
  ```

- Climb the ladder: **get** shows a new Worker pod `Pending` and the old one
  still `Running`; **describe** the `Pending` one, and read under Events:

  ```
  0/5 nodes are available: 5 Insufficient memory. preemption: 0/5 nodes are available: 5 Preemption is not helpful for scheduling.
  ```

- Resolved on **describe**. Heartbeats never stopped: a rolling update stops
  the old pod only once its replacement is ready.
- Undo it with `kubectl rollout undo deployment/worker`.

### Scale API up and down

- Press **Ask again** a few times: three replica names, each with its node.
- Scale to five ("Scale API" in the README), and read
  `kubectl get pods -l app=api -o wide`: spread, as the constraint prefers,
  not a set number per node. Ask again a dozen times; five names come back.
- Scale to one: every answer comes from one replica, on one node, as under
  compose. Put it back to three.
- Compare `docker compose up -d --scale api=3`: the same idea, but here the
  replicas can be on different machines.
- `kubectl scale` did not change `api.yaml`, which still says three. Say what
  the next `kubectl apply` would do, and why at work you change the file and
  apply it.

### Route by path through Traefik

- An Ingress over the NodePort ("Route by path with an Ingress" in the
  README): one shared port, 80, for the cohort, routed by host and path.
- **Traefik**, the ingress controller RKE2 runs on every node, reads your
  Ingress. The Ingress is only the rules.
- Your host, `<your namespace>.localhost`, is yours alone: everyone's rules
  share one Traefik, and two students' `/` would collide. Say why it looks
  wrong in a manifest, and why it works: your browser sends it through the
  forward, and Traefik only reads it.
- Open `http://<your namespace>.localhost:18081` through the
  [Ingress forward](../../docs/browser-access.md#ingress). `18081` is your
  laptop's end; on the cluster, the cohort shares port 80. Read
  `kubectl describe ingress clusterboard`: `/api` to API's pods, `/` to Web's.
- From your Student VM, where that name means the VM itself, name a node and
  set the host: `curl -H "Host: <your namespace>.localhost" http://10.200.0.10/`.
- `/api` is not swallowed by `/`: the longest matching path wins. The
  dashboard's calls to API now go from Traefik straight to API, bypassing
  Web's nginx.
- Try a host that matches no rule, and read Traefik's `404 page not found`.
- `ingressClassName: traefik` is written out though this cluster would guess
  it: on a cluster with two ingress controllers, an Ingress naming neither is a
  guess.
- See Traefik's certificate on 443 once, from your Student VM, with
  `curl -vk https://10.200.0.10/`: its own default one, trusted by nothing.
  TLS stays a question here; this workshop does not set it up.

### Roll out v2.0.0 while it serves

- Watch the dashboard's large top panel: purple for v1.0.0, olive for
  v2.0.0.
- Update API, and record why ("Roll out v2.0.0" in the README):

  ```sh
  kubectl set image deployment/api api=<repository>:api-v2.0.0
  kubectl annotate deployment/api kubernetes.io/change-cause="API v2.0.0"
  kubectl rollout status deployment/api
  ```

- Press **Ask again** throughout: the panel flips between purple and olive,
  then settles on olive.
- `maxSurge: 1`, `maxUnavailable: 0`, and `minReadySeconds: 10` in `api.yaml`:
  start one new replica, wait until it has been ready ten seconds, stop one
  old one, repeat. Three replicas served throughout.
- From `kubectl get replicasets -l app=api -o wide`, explain how a Deployment
  updates: a new ReplicaSet for the new pod template, scaled up as the old one
  scales down. Say why the old ones stay, at zero.
- From `kubectl rollout history deployment/api`, say which revision each line
  is, and why only v2.0.0 has a cause.
- A `502 Bad Gateway` during the rollout: a stopping old replica can be sent a
  request before Traefik learns it is going. Add it to your production list.

### Roll it back

- Pretend v2.0.0 is broken ("Roll back" in the README):

  ```sh
  kubectl rollout undo deployment/api
  kubectl rollout status deployment/api
  ```

- The panel goes back to purple, one replica at a time.
- Read the history again, and explain why the revision before v2.0.0 became
  the newest: a rollback is not a new version. It scales the old ReplicaSet
  back up, and renumbers its pod template as the newest.
- It worked because `api-v1.0.0` still exists and still means what it did. Say
  what a rollback would have done had both versions been pushed as `latest`.
- `set image` and `rollout undo` did not change `api.yaml`. At work, the tag
  changes in the file, in git, and applying the file is the rolling update, as
  in homework 4.

### Learn what a cloud controller does from a LoadBalancer that never arrives

- Read `kubectl get service` ("A LoadBalancer that never arrives" in the
  README): `web-lb` is a `LoadBalancer` Kubernetes Service, and its
  `EXTERNAL-IP` is `<pending>`.
- `kubectl describe service web-lb` shows no events: nothing failed, because
  nothing tried.
- On a cloud, the **cloud controller** sees a LoadBalancer Kubernetes Service,
  has the cloud build a load balancer, and writes its address into
  `EXTERNAL-IP`. This cluster is on AWS, but its cloud controller is not
  connected to AWS, and ServiceLB, RKE2's stand-in, is off.
- `web-lb` works anyway through its node port: check it with `curl` from your
  Student VM. A LoadBalancer Kubernetes Service is also a NodePort one, and a
  load balancer is built on node ports.
- Say what this cluster would need for `EXTERNAL-IP` to fill in, and check
  `web-lb` before you clear your namespace: still `<pending>`.

### Run the troubleshooting rounds

So far you caused every failure. Now the instructor plants one at a time in
your namespace, unnamed, in any component. The room does two rounds. A third
only happens if the hour still has time after the interview pictures below.
You have the [diagnostic ladder](../../docs/diagnostic-ladder.md), your
diagnostic log, and the round's time limit.

- Clear your namespace when asked, and say so in the chat:

  ```sh
  kubectl delete -f k8s/session-04/
  kubectl delete events --all
  ```

  That deletes Db's claim and data; the planted failure brings its own.
  Deleting events clears your oom-kill and pending-request from round one.
- When your failure is in, restart your NodePort forward
  ([When the NodePort changes](../../docs/browser-access.md#when-the-nodeport-changes)),
  and open `http://localhost:18082`. Rounds have no Ingress.
- Climb the ladder from the first rung, every round, whatever you suspect:
  - Write the **symptom** first, exactly: what the dashboard did, and the line
    `kubectl get pods` gave you.
  - Climb one rung at a time; stop at the rung that explains it.
  - Write the **diagnosis**: the rung, and the exact line that told you.
- The broken manifest is not in your repo, so fix the live object:
  `kubectl edit`, `kubectl set`, `kubectl patch`, or `kubectl rollout undo`.
  Check the dashboard recovers: served-by, a climbing hit count, new heartbeats.
- Write the **fix**, and the manifest line you would change so the next
  `kubectl apply` would not bring the failure back.
- If time is called first, note how far you got and your rung. That is a
  result too: it shows which rung to practise.
- Between rounds, clear your namespace and its events, so each round's events
  are its own:

  ```sh
  kubectl delete -f k8s/session-03/
  kubectl delete events --all
  ```

- Never clear it with `kubectl delete secret --all`, or any `--all` that covers
  Secrets. Your namespace holds `student-token`, the Secret behind your
  kubeconfig, and deleting it locks you out.
- Keep findings out of the chat until the debrief: the next round may give
  your failure to someone else.
- When asked, share your screen and climb aloud, saying each rung and what you
  expect before you run it.

After the last round, answer:

- Which failure took you longest, and which rung would have found it sooner?
- Two of the failures you may have met look the same from the browser: every
  pod `Running`, and the dashboard's calls to API failing. Which one question
  tells them apart?
- Which failure did you first try to fix in the wrong place, and what misled
  you?

### Whiteboard it, and argue whether it is ready

This is the interview debrief. The instructor plays the interviewer. In the
room you draw two of the four pictures. Homework 4 is where you draw all four,
aloud, to three minutes.

- From memory, draw these two from
  [your project story](../interview/project-story.md), on the shared whiteboard
  or on paper held to the camera. Narrate as you draw.
  - Picture 1, one request, from the browser to Db.
  - Picture 3, where the configuration and the data live.
- Answer those two pictures' questions: how does Web find API, and what
  happens to Db when its node goes.
- Worker, and Traefik, stay in the project story. Draw them when you rehearse
  homework 4, and be ready for "how do you know Worker is alive?" and "why did
  the Ingress come after the NodePort?"
- Answer "is this production ready?" from your list, for one defect you
  watched go wrong. What went wrong, why it matters at work, and what you
  would do instead.
- Leave with two lists: the defects you argued best, for your homework 4 memo,
  and the follow-ups you could not answer, the question bank entries to read
  first.

## Planted failures in this session

Two you cause yourself, before the troubleshooting rounds. The README shows
each one's exact output.

| Planted failure | How you meet it                                      | Symptom                                                    | Rung that resolves it     |
| --------------- | ---------------------------------------------------- | ---------------------------------------------------------- | ------------------------- |
| oom-kill        | `head -c 100m /dev/zero \| tail` inside Web          | Web's `RESTARTS` climbs; the dashboard goes for seconds    | describe (its Last State) |
| pending-request | Worker asking for 16Gi of memory in a rolling update | A new Worker pod `Pending`; the old one still `Running`    | describe (its Events)     |

Then the troubleshooting rounds: failures of kinds this workshop has taught,
mostly on a different component than before, one at a time, and unnamed.

## End on what you would change

- Clusterboard is on the cluster, sized, scaled, updated, rolled back, and
  routed by path. You have diagnosed failures nobody named for you.
- It is still a dev environment. Say, a sentence each, the defects you would
  fix before anyone relied on it: homework 4's memo, and the second half of
  every question bank answer.

## Homework

[Homework 4](../homework/hw4.md): roll API from v1.0.0 to v2.0.0 and back the
way work does, capturing the output; write your production-readiness memo; and
rehearse your project story aloud until it fits in three minutes.

## Words to get right

From [GLOSSARY.md](../../GLOSSARY.md): still no bare "service". `web`, `web-lb`,
`api`, and `db` are Kubernetes Services; "load balancer" is one way to expose a
Kubernetes Service, not what one is. New this session: **request**, **limit**,
**quality of service class**, **ReplicaSet**, **rolling update**, **rollback**,
**Ingress**, **ingress controller**, **cloud controller**. A **replica** is one
pod of a Deployment, and a **Deployment** is the object; deploying is what you
have done all workshop. A **planted failure** is put there on purpose, and your
**diagnostic log** is where each one ends up.

## Supplement

Optional, on the k3s and Clusterboard of Session 3's supplement: [operating
Clusterboard from the node's side](../supplemental/index.html). You turn on
ServiceLB and watch `web-lb` get the address this session's never did, give your
own Traefik the Ingress, and read the rest from the node: an OOM kill in the
kernel's log and the pod's cgroup, the allocatable memory the scheduler compares
requests with, and the containers and images a rollout and a rollback swap. WSL
and Ubuntu tracks. Set up with the
[supplement setup guide](../../docs/supplement-setup.md), and open it with
`task supplement:open`.
