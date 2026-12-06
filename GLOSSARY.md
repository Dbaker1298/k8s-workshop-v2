# Docker + Kubernetes course

A four-session, self-paced course that migrates **Clusterboard**, a 3-tier
application, from docker-compose to a single-node k3s cluster, both on the
learner's **own VM**. This glossary exists because the course teaches two systems
that use the same words for different things, and a learner who conflates them
stays confused for the remaining sessions.

**The rule that matters most:** never write a bare "Service". Always qualify it as
**compose service** or **Kubernetes Service**. This applies to prose, slides, code
comments, variable names, and issue titles.

## Clusterboard

**Clusterboard**:
The course's application. It reports the identity of whichever replica served the
current request, so that scaling and updating become visible on screen rather than
inferred from command output.
_Avoid_: the app, the demo, the project

**Web**:
The Clusterboard component that renders the dashboard in a browser.
_Avoid_: frontend, client, UI

**API**:
The Clusterboard component that answers requests from Web and reports its own
served-by identity. The component learners scale.
_Avoid_: backend, server, service

**Worker**:
The Clusterboard component that does work no request asks for. On a timer, it
counts the recent hits and records the result as a heartbeat. Nothing sends it
requests, so it is unreachable by design, and can only be observed through its logs
and its database writes. It stands in for the background work most real systems
have, such as sending queued email or building reports.
_Avoid_: background service, daemon, cron

**Db**:
The Clusterboard component that stores hits and heartbeats. Postgres.
_Avoid_: database tier, data layer, store

**Served-by**:
The identity of the replica that answered a given request: its replica name, its node,
and its version. The three fields the whole curriculum hangs on.
_Avoid_: instance info, host info, metadata

**Hit**:
One recorded request to API.
_Avoid_: request count, visit, event

**Heartbeat**:
One record written by Worker proving it is alive and doing work.
_Avoid_: tick, pulse, healthcheck

**Tick**:
One round of Worker's loop, run on a timer. A tick writes a heartbeat, so the two
are not synonyms: the tick is the work, the heartbeat is the record it leaves.
_Avoid_: using "tick" for the heartbeat it writes; beat, cycle, iteration

## Terms that collide between Docker and Kubernetes

**Container**:
A running instance of an image. Under Kubernetes a container is always inside a pod;
it is never the unit you schedule, scale, or delete.
_Avoid_: using "container" for a pod

**Pod**:
The smallest unit Kubernetes schedules, holding one or more containers. The thing that
gets created, deleted, and replaced: a pod is never moved to another node, only replaced
by a new one.
_Avoid_: using "pod" for a container, or for a Deployment

**Pod sandbox**:
What the kubelet has the container runtime create first for each pod: the Linux
namespaces its containers share (network, IPC, hostname) and its cgroup, held open by a
small `pause` process. `crictl pods` lists sandboxes; `crictl ps` lists the containers in them.
_Avoid_: pause container, infra container (both name only the process)

**Compose service**:
A named entry in a compose file. A definition of how to run one component on one host,
and also the DNS name its containers answer to.
_Avoid_: bare "service"

**Kubernetes Service**:
A stable network identity that routes traffic to whichever pods currently match its
selector. Unrelated to a compose service beyond the shared word.
_Avoid_: bare "service"; "load balancer" (that is one exposure type, not the concept)

**Bridge network**:
The private network compose creates on one host, where each compose service's
containers answer to its name. It ends at the edge of that host, your **own VM**.
_Avoid_: network (ambiguous), cluster network

**Cluster network**:
The network every pod on every node joins, with an address of its own per pod.
Those addresses change whenever a pod is replaced, so nothing should address a pod
directly.
_Avoid_: bridge network, overlay (that is one way of building it)

**ClusterIP**:
The stable virtual address a Kubernetes Service gets, from a range kept apart from
pod addresses and reachable only from inside the cluster; cluster DNS resolves the
Kubernetes Service's name to it. Also the default type of Kubernetes Service.
_Avoid_: pod IP, internal IP

**kube-proxy**:
The part of every node that turns each Kubernetes Service into rules in the node's
kernel, so a packet for its ClusterIP or NodePort reaches one of its ready endpoints.
It writes the rules and forwards nothing itself.
_Avoid_: proxy (it is not in the packet's path), load balancer

**Endpoint**:
The address and port of one pod behind a Kubernetes Service, listed in its
EndpointSlice and marked ready or not by the pod's readiness probe. kube-proxy sends
traffic only to ready ones.
_Avoid_: backend; pod (an endpoint is the pod's address, not the pod)

**Node**:
A machine in the Kubernetes cluster. The course's cluster has one: your **own VM**,
from Session 2 on. Running compose in Session 1 does not make it a node.
_Avoid_: using "node" for a machine running compose, or for a server generally

**Deployment**:
The Kubernetes object that maintains a desired number of replicas of a pod. Distinct
from **deploying**, the act of shipping the application, which is what the course
does across all four sessions.
_Avoid_: using "deployment" for the act of deploying; "deploy" as a noun

**Replica**:
One pod among the identical set a Deployment maintains. Under compose, the equivalent
is a scaled compose service instance, which is not a replica.
_Avoid_: instance, copy, node

**Restart policy**:
The rule for restarting a container that exits, in place, on the same machine and
never on another. Compose sets one per compose service, and a pod has one too,
whose restarts are what the `RESTARTS` column counts.
_Avoid_: using "restart" for a pod being replaced

**Deployment controller**:
The control loop that keeps a Deployment's ReplicaSets, and through them its pods,
matching what the Deployment asks for. A lost pod is replaced by a new one, with a
new name, that the scheduler may place on any node; compose has no equivalent.
_Avoid_: restart policy; self-healing (that names the effect, not the mechanism)

**Named volume**:
Storage managed by the container runtime on one host, outliving the container that
uses it. The compose-side answer to persistence.
_Avoid_: volume (ambiguous), mount, disk

**PersistentVolumeClaim**:
A request for storage made by a workload, which Kubernetes satisfies by binding it to
a PersistentVolume. The claim is what a workload references; it is the noun learners
write.
_Avoid_: PVC in prose (fine in commands), volume, disk request

**PersistentVolume**:
The actual storage that satisfies a PersistentVolumeClaim. Learners rarely write one
directly, because a StorageClass creates it on demand.
_Avoid_: volume, persistent disk

**StorageClass**:
The named policy that decides how a PersistentVolume gets created when a claim asks
for one. Which StorageClass is in use determines whether storage can move between
nodes.
_Avoid_: storage driver, provisioner (that is the implementation behind it)

**Image**:
An immutable filesystem plus metadata that a container runs from. Identified by
digest; usually referenced by tag.
_Avoid_: build, artifact, snapshot

**Tag**:
A mutable human-readable pointer to an image. This project uses
component-prefixed semantic tags, and treats `latest` as an anti-pattern because it
leaves nothing to roll back to.
_Avoid_: version (a tag is a pointer, not a guarantee)

**Digest**:
The content hash that identifies an image exactly. The only reference that cannot
change underneath a running workload.
_Avoid_: hash, sha, checksum

**Configuration**:
Values supplied to a component from outside its image. Under compose these are
environment entries; under Kubernetes the same values come from a **ConfigMap**, or a
**Secret** when they are sensitive. Same intent, three different nouns.
_Avoid_: settings, config file, env (when the Kubernetes object is meant)

**Linux namespace**:
A kernel feature that gives a process its own view of one system resource: its network,
its process IDs, its hostname, its mounts. A container is processes in a set of them.
Not a Kubernetes **namespace**, which is a scope in the cluster's API.
_Avoid_: a bare "namespace" when the kernel's is meant

**Cgroup**:
A kernel control group: a set of processes the kernel accounts for and limits together.
`--memory` under Docker and a memory limit under Kubernetes both set one cgroup's
`memory.max`.
_Avoid_: container (the cgroup is what the limit applies to), sandbox

## Operating on the cluster

**ConfigMap**:
The namespaced object holding non-sensitive configuration as keys and values, fed
to containers as environment variables or files. It replaces compose
`environment:` entries.
_Avoid_: config, config file

**Secret**:
The namespaced object holding sensitive configuration. Anyone allowed to read it
sees its values in base64, not encrypted, so what protects it is who that is.
_Avoid_: encrypted config, password file

**ReplicaSet**:
The object a Deployment creates for each version of its pod template, holding that
version's replicas.
_Avoid_: using "ReplicaSet" for the Deployment

**Rolling update**:
A Deployment moving its replicas from the old ReplicaSet to a new one a few at a
time, starting new replicas and waiting for them to be ready before stopping old
ones, so the component keeps answering throughout.
_Avoid_: redeploy, restart

**Rollback**:
Returning a Deployment to an earlier pod template, as a rolling update back to its
old ReplicaSet. Possible only while that ReplicaSet is kept, and its image still
exists under the same reference.
_Avoid_: revert (that is what you do to the file, in git)

**Request**:
The CPU or memory the scheduler reserves for a container on a node. A pod whose
requests fit no node stays `Pending`.
_Avoid_: minimum, allocation

**Limit**:
The most CPU or memory a container may use. Past its memory limit a container is
killed, `OOMKilled`; at its CPU limit it is only held back.
_Avoid_: quota (a ResourceQuota is a different, namespace-wide object), cap

**Quality of service class**:
The class Kubernetes gives a pod from its requests and limits: Guaranteed,
Burstable, or BestEffort. It decides which pods go first when a node runs short.
_Avoid_: QoS in prose (fine in commands), priority (a different mechanism)

**Ingress**:
The namespaced object holding routing rules, by host and path, from outside the
cluster to Kubernetes Services. It does nothing until an ingress controller reads
it.
_Avoid_: ingress controller, load balancer

**Ingress controller**:
The running software that reads the Ingresses of its ingress class, in every
namespace, and routes traffic by their rules. On your cluster, Traefik, which k3s
bundles.
_Avoid_: Ingress (the rules, not the router)

**Cloud controller**:
The part of a cluster that asks a cloud for infrastructure, such as a load balancer
for a LoadBalancer Kubernetes Service. A learner's cluster has no cloud behind
it: k3s's own cloud controller knows only the node itself, and its load-balancer
part, **ServiceLB**, is switched off, so `EXTERNAL-IP` stays `<pending>`.
_Avoid_: cloud provider, load balancer

**ServiceLB**:
The load-balancer controller k3s bundles, in place of a cloud's: for each
LoadBalancer Kubernetes Service it runs a small pod on every node, on a host port,
and writes the nodes' addresses into `EXTERNAL-IP`. Switched off by
`task cluster:up`; on in the Session 4 supplement.
_Avoid_: klipper (the name of its image), cloud controller

## Platform

**k3s**:
The Kubernetes distribution each learner's cluster runs, made by `task cluster:up`: one
service that is the control plane and the only node at once. Relevant because it ships
Traefik as its ingress controller, local-path as its default StorageClass, and its own
**containerd**, and keeps the cluster's state in SQLite rather than etcd.
_Avoid_: k8s, vanilla Kubernetes

**containerd**:
The container runtime on the cluster's node: k3s's own, separate from the Docker on
the same machine. Images built with Docker reach it through a registry, as the course
moves them, or by importing one by hand, and `sudo k3s crictl images` lists what it holds.
_Avoid_: Docker, the Docker daemon

**Container runtime interface**:
The contract a Kubernetes node uses to talk to whichever runtime it has. The reason
the cluster can run Docker-built images without Docker.
_Avoid_: CRI in prose (fine in commands), runtime shim

**Namespace**:
A scope within the cluster, and the boundary a user's permissions can stop at. On a
shared cluster, each person or team gets one. Every learner's work goes in the
namespace `alex`, the only one the context `alex` may touch. It is a place, not an identity.
_Avoid_: project, tenant, environment

**Kubeconfig**:
The credential and connection details kubectl uses to reach the cluster, in
`~/.kube/config`. `task cluster:up` writes it with two contexts: `alex`, scoped to the
namespace `alex`, which every lesson uses, and `admin`, k3s's administrator.
_Avoid_: config, cluster credentials, cert

**Own VM**:
The Linux machine a learner works from, with root: Ubuntu 24.04, on its own or under
WSL2, set up with `docs/setup.md`. It runs compose in Session 1, `kubectl`
throughout, and from Session 2 it is also the cluster's only **node**. The
**supplements** run on it too.
_Avoid_: Student VM, laptop, workstation

**Terminal**:
A shell on the **own VM**: Ubuntu's terminal, or the Ubuntu window under WSL. Not a
session: here that word belongs to a **Session** of the course.
_Avoid_: session, SSH, shell session

## Course

**Session**:
One of the course's four parts, about three hours each, taken at the learner's
own pace. Each is described by goals rather than timings.
_Avoid_: lesson, class, module, lecture; using it for a **terminal**

**Homework**:
Work assigned after a session, either hands-on reproduction or research, each tagged
with the interview questions it feeds.
_Avoid_: assignment, exercise, lab

**Supplement**:
Optional hands-on work after a session, done alone on an **own VM**, that goes below
what the session shows, such as reading a container from the kernel's side. Not
homework: nothing reviews it.
_Avoid_: lesson, extra credit, bonus lab; using it for **pre-work**

**Pre-work**:
Optional hands-on work before Session 1, for a learner who lacks a skill the course
assumes. Git basics is pre-work, not a supplement: it goes beside the course, not
below a session.
_Avoid_: supplement, Session 0, prerequisite course

**Lab**:
Hands-on work done during a session, on the learner's own VM: under compose in
Session 1, on its cluster from Session 2.
_Avoid_: exercise, activity, demo (a demo is watched, a lab is done)

**Planted failure**:
A defect introduced on purpose so learners diagnose a specific symptom. Each one must
fail in exactly the documented way, or the exercise is ruined.
_Avoid_: bug, broken manifest, gotcha

**Diagnostic ladder**:
The fixed ordered sequence of commands learners apply to any failure, so that
troubleshooting is a procedure rather than intuition.
_Avoid_: debugging steps, checklist, workflow

**Diagnostic log**:
A learner's own record of each failure they met, in three lines: the symptom, the
diagnosis, and the fix. The raw material for the third part of the project story.
_Avoid_: notes, incident report

**Manifest skeleton**:
A Kubernetes manifest with the pedagogically important fields left as gaps for
learners to complete.
_Avoid_: template, stub, boilerplate

**Question bank**:
The set of interview questions, each carrying an example weak answer and the
follow-up an interviewer would ask next. Dev-environment questions also carry a
model answer. Production model answers are in a file of their own, read after homework
4's memo.
_Avoid_: quiz, FAQ, study guide

**Project story**:
The three-minute narrative a learner fills in to explain this project in an interview.
A template to complete, never a script to recite.
_Avoid_: pitch, summary, elevator pitch

**Production-readiness memo**:
The learner's own written list of defects in the dev environment and how they would
fix each. The artifact that generates the production half of their interview answers.
_Avoid_: report, writeup, postmortem

**Course repo**:
The public repository a learner forks, `Dbaker1298/k8s-workshop-v2`. Every piece of
learner-facing content is authored here.
_Avoid_: student repo, main repo, practice repo

## Git

**Practice repo**:
The public repository `Dbaker1298/git-practice`, where a learner opens a first pull
request during Git basics. Mistakes there cost nothing; the maintainer reviews every
pull request.
_Avoid_: course repo, test repo, sandbox

**Fork**:
A learner's own copy, on GitHub, of a repository they cannot push to: the course repo
or the practice repo. Their work is pushed there.
_Avoid_: clone (that is the copy on the own VM), copy

**Remote**:
A named address of a repository that a clone fetches from or pushes to. A learner's
clone of the course repo has two: `origin`, their fork, where they push, and
`upstream`, the course repo, where new material comes from.
_Avoid_: server, GitHub (when the remote is meant)

**Pull request**:
A request to merge one branch into another, reviewed before it reaches `main`.
_Avoid_: PR in prose (fine in commands and headings), merge request
