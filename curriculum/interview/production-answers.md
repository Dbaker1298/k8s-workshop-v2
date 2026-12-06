# Production model answers

Read this after you have written homework 4's memo, not before: the memo is
yours only if you wrote it without these. The
[question bank](question-bank.md) keeps each question, its weak answer, and its
follow-up. Compare your memo with these answers, and do not rewrite it.

### P1. Your database got stranded on one node. What went wrong, and what would you do instead?

**Model answer.** Db's PersistentVolumeClaim used the local-path StorageClass,
which keeps the data in a directory on one node and pins the PersistentVolume
there. When Db's node was cordoned and its pod deleted, the new pod stayed
`Pending`: on one node, `1 node(s) were unschedulable`; on a cluster of five, the
other four `didn't match PersistentVolume's node affinity`. API went `0/1` and
the dashboard failed. In the course that was deliberate. In production, one node failure takes
the database down until the node returns, or for good if its disk is lost. I would
put the data somewhere that outlives any one node: network-attached cloud block
storage through its CSI driver, or replicated in-cluster storage such as Longhorn
or Ceph. Or take the database out of the cluster (see P2).

### P2. Should a database run in Kubernetes at all?

**Model answer.** It depends on who will operate it. A managed database, such as
RDS or Cloud SQL, runs replication, failover, backups, point-in-time recovery, and
patching for you. For most teams that is the right default, and API and Worker
just get a connection string from a Secret. Running it in the cluster can make
sense if you need portability, cannot use a cloud, or have the expertise. Then use
a StatefulSet, which gives each replica a stable name and its own claim, or
better, an operator such as CloudNativePG, which handles replication and failover.
Our Db is a single Deployment with `Recreate`: fine for a course, not for
production.

### P3. How would you back up this database?

**Model answer.** Right now nothing backs it up. Its only copy is a directory on
one node, so losing that disk loses everything. I would add a logical backup:
`pg_dump` from a scheduled CronJob to object storage, simple and portable, but
only as fresh as the last run. For anything that matters, add physical backups:
a base backup, with `pg_basebackup` or a tool such as pgBackRest, plus continuous
WAL archiving, which together restore to any point in time. WAL cannot be
replayed onto a logical dump. A managed database or an operator does this for
you. First set the recovery point
and recovery time objectives: how much data you can afford to lose, and how long
you can be down. Keep backups outside the cluster and the account they protect.
And test restores regularly: a backup never restored is a hope, not a backup.

### P4. How would you manage secrets in production?

**Model answer.** A Kubernetes Secret is encoded, not encrypted:
`kubectl get secret db -o yaml` shows the password in base64, and `base64 -d`
reveals it. What protects a Secret is who can read it: RBAC on the API, and
access to the cluster's datastore, etcd on most clusters, SQLite on our k3s. So
turn on encryption at rest for Secrets (ours is off: `sudo k3s secrets-encrypt
status` says `Disabled`; check your distribution), and restrict who can read
Secrets. Never commit Secrets to git;
that is why the password is not in `secret.yaml`. Source them from a secrets
manager such as Vault or a cloud one, synced in by the External Secrets Operator,
or keep them encrypted in git with Sealed Secrets or SOPS. And plan rotation:
Postgres sets its password when it first creates its data, so changing only the
Secret locks API and Worker out. Rotation is a process, not a config change.

### P5. How would you secure the images and the containers that run them?

**Model answer.** For the images: scan them in CI for known vulnerabilities, with
a tool such as Trivy or Grype, and fail the build on serious ones. Keep them
minimal: API and Worker are on `scratch`, with nothing to scan but the binary. Pin
by digest, not tag: a tag can be moved to a different image, and only a digest
guarantees what runs. Sign images and verify signatures at admission if you need
provenance. For the containers: our images already run as non-root, but nothing on
the cluster enforces it. I would give every pod a `securityContext` with
`runAsNonRoot: true` and the `RuntimeDefault` seccomp profile, and every
container its own `securityContext` with `readOnlyRootFilesystem: true`,
`allowPrivilegeEscalation: false`, and all capabilities dropped. Then label the
namespaces to enforce the Pod Security `restricted` profile, which refuses any
pod missing those. Our namespace enforces `baseline`, which blocks privileged
pods but allows root.

### P6. How would you set resources in production?

**Model answer.** Requests are what the scheduler reserves; limits are the most a
container may use. Set requests from what the component actually uses, measured
with `kubectl top` or, better, metrics over time. Too low overcommits nodes; too
high pays for idle reservations. A memory limit is enforced by killing: we watched
Web get `OOMKilled`, exit code 137, at 64Mi, so set it above the real peak. CPU
limits only throttle, and many teams leave them off where latency matters.
Requests and limits together set the quality of service class. Db is Guaranteed,
requests equal to limits, so it is evicted last; API, Web, and Worker are
Burstable. On a shared cluster I would add a ResourceQuota and a LimitRange per
namespace, so one tenant cannot take the whole cluster. Ours has neither.

### P7. You scaled API by hand. How would it scale in production?

**Model answer.** With a HorizontalPodAutoscaler. It watches a metric, usually CPU
as a percentage of the request, and changes the Deployment's replica count to hold
the target, between a minimum and a maximum. It needs metrics-server, and requests
set, since utilisation is measured against them. The minimum should survive losing
a node: at least two, on different nodes. API's topology spread constraint only
prefers that (`ScheduleAnyway`), so replicas can still share a node; to
guarantee it, use `DoNotSchedule` or a required pod anti-affinity. More pods help only while nodes have room, so pair it with a cluster
autoscaler, which adds nodes when pods are `Pending` for lack of room. And take
the replica count out of the file, or every apply resets what the autoscaler set.

### P8. Your LoadBalancer Kubernetes Service sat in `<pending>`. What went wrong, and what would you do instead?

**Model answer.** Nothing failed, because nothing tried. A `type: LoadBalancer`
Kubernetes Service asks someone else to build a load balancer. On a cloud, the
cloud controller manager sees it, has the cloud create one, and writes its address
into `EXTERNAL-IP`. Our cluster has no cloud behind it, and k3s's own stand-in,
ServiceLB, is switched off, so the address stays `<pending>` forever. It still works as a NodePort, because a
LoadBalancer Kubernetes Service is built on node ports. In production, on a
cloud, run its cloud controller manager or load balancer controller: on AWS,
with the nodes started for an external cloud provider, an IAM role allowed to
build load balancers, and subnets tagged for the controller to use. On bare
metal, use MetalLB
or kube-vip to hand out addresses from a pool you own. Or put an external load
balancer in front of the ingress controller's node ports, and expose everything
through one Ingress.

### P9. How would you handle TLS and certificates?

**Model answer.** The course has none: the dashboard is plain `http`. In
production, TLS terminates at the ingress controller: the Ingress gets a `tls:`
section naming the host and a Secret holding the certificate and key. I would not
manage those Secrets by hand. cert-manager watches Ingresses and Certificate
resources, gets certificates from an issuer, stores them in Secrets, and renews
them before they expire. For public names the issuer is an ACME CA such as Let's
Encrypt, proving control of the domain with an HTTP-01 or DNS-01 challenge; for
internal names, a private CA. Traffic inside the cluster is still plain text. If
that matters, a service mesh adds mutual TLS between pods, issuing and rotating
those certificates itself.

### P10. Your cluster has one control plane node. What happens when it fails, and what would you change?

**Model answer.** Ours is one node, control plane and worker at once, so when it
stops, everything stops, Clusterboard included. On a cluster with separate
worker nodes, running pods keep running, because the kubelets there keep their
containers up. But nothing can change: no scheduling, no rescheduling off a
failed node, no scaling, no rollouts, no `kubectl`. And the cluster's state, in
etcd, or SQLite on our k3s, is on that one disk. For high availability, run three or
five control plane nodes, always an odd number, because etcd needs a majority to
agree. Three survive one failure. Put them in different failure zones, with a load
balancer or a fixed registration address in front of the API servers. Take regular
etcd snapshots and store them off the cluster. Keep workloads off the control
plane with a taint; on our one node there is nowhere else for them.

### P11. What stops one pod from talking to another, and what would you add?

**Model answer.** On this cluster, nothing. Kubernetes lets every pod connect to
every other pod, in any namespace, until a NetworkPolicy says otherwise, and there
are none here. Any pod on the cluster can connect to our Db on 5432; only the
password stops it. I would give each namespace a default-deny policy for ingress
traffic, then allow only what the architecture needs: Web to API on 8080, API and
Worker to Db on 5432, and the ingress controller to Web and API. Then restrict
egress too, so a compromised pod cannot reach arbitrary addresses. This needs a
CNI, or a policy controller, that enforces them; k3s's built-in one does.

### P12. How would you know something was wrong before users told you?

**Model answer.** In the course we found out by looking: `kubectl get`, the
logs, and the dashboard. `kubectl logs` keeps only the current run and the one
before, and loses everything when the pod is deleted. In production, ship every
container's logs to a central store such as Loki or Elasticsearch, so they outlive
pods. Collect metrics with Prometheus, both from Kubernetes (restarts, readiness,
`OOMKilled`, `Pending` pods, Kubernetes Services with no ready endpoints) and from
Clusterboard's own components (request rate, errors, latency). Alert on symptoms
users feel, such as error rate and latency, not on every restart. Worker needs its
own alert, on the newest heartbeat's age: a stuck Worker produces no errors, just
silence. Tracing helps once requests cross several components.

### P13. How would code get from a commit to the cluster?

**Model answer.** In the course, by hand: `docker build`, `docker push`,
`kubectl apply`, and `kubectl set image`, which left the cluster different from
the files. In production, CI on every commit runs the tests, builds and scans the
images, pushes them tagged with the version or commit, and records their digests.
Deploying is then a git change to the manifests, to the new tag or digest. With
GitOps, a controller in the cluster, such as Argo CD or Flux, watches the
repository, applies it, and reverts manual changes. So git is the single record of
what runs, a rollback is a revert, and nobody needs cluster credentials on their
laptop. To run the same manifests in several environments, use Kustomize overlays
or a Helm chart to vary only what differs.

### P14. How would you upgrade the cluster, or take a node down for maintenance, without an outage?

**Model answer.** Drain one node at a time: `kubectl drain` cordons it and evicts
its pods, which their controllers recreate elsewhere. A PodDisruptionBudget caps
how many of a component's pods a voluntary disruption, like a drain, may take down
at once. For API I would set `minAvailable: 2`, so a drain waits rather than
taking two replicas at once. That only helps if the replicas are on different
nodes, which API's constraint only prefers, so require it as in P7, and if the
other nodes have room for the replacements, or the drain stalls. Db is the problem: one
replica, pinned by local-path, so draining its node strands it (P1), and a PDB for
it would block the drain forever. Upgrade the control plane first, then the worker
nodes, one minor version at a time, after reading the release notes for removed
APIs and components, as dockershim was removed in Kubernetes 1.24, and for the
components your distribution bundles, such as its ingress controller: an upgrade
that replaces one breaks every Ingress that still names the old one. On a
one-node cluster like ours, a drain takes everything down: there is nowhere for
the pods to go.

### P15. During your rolling update, a request failed with a 502. Why, and how would you make it zero-downtime?

**Model answer.** In the course every request was answered, but under heavier
traffic one could get `502 Bad Gateway`. Deleting a pod starts two things at once: the kubelet sends
the container SIGTERM, and the endpoint controllers take the pod out of the
Kubernetes Service. Traefik and each node's routing learn of it a moment later, so
a request can still reach a pod that is already stopping. The fixes: a short
`preStop` sleep, so the pod keeps serving for a few seconds while everyone learns
it is going. Graceful shutdown in the program, which API already has: on SIGTERM
it finishes in-flight requests before exiting. A `terminationGracePeriodSeconds`
longer than both. And retries at the ingress for idempotent requests.

### P16. Your cluster is one machine. What would a production cluster need to keep running through failures?

**Model answer.** Ours survives a pod failing: API keeps serving when a replica
dies, and Db's data outlives its pod. It does not survive losing the machine:
one VM is the control plane, the only node, and Db's disk, so when it fails,
everything stops. Production
starts from the failures you must survive: a pod, a node, a zone, perhaps a
region. Then every layer needs redundancy across them. The control plane: three
or five nodes across zones, behind a load balancer (P10). The workers: across
zones, with spare room, so the pods from a lost node or zone have somewhere to
go. The workloads: at least two replicas of anything stateless, required to
spread across nodes and zones, with PodDisruptionBudgets so a drain never
evicts too many at once (P7, P14). A budget gates only evictions: a rolling
update has its own limits, `maxUnavailable` and `maxSurge`, and a node that
reboots or dies without a drain is covered only by having replicas elsewhere. The data: replicated, or managed outside the
cluster, with backups you have restored (P1 to P3). The way in: a redundant load
balancer and ingress. And the cluster's own state: etcd snapshots kept off the
cluster, and a written, rehearsed procedure to rebuild from them. Then test it:
drain nodes, kill a zone's nodes in a game day, and measure the recovery. HA
nobody has tested is a hope.

### P17. How would you harden the cluster itself? Have you worked to the CIS Benchmark or a STIG?

**Model answer.** Not to a standard in this course. Our k3s runs with its
defaults, plus two controls on the namespace `alex`: Pod Security `baseline`,
and a role that keeps `alex` inside it. The `admin` kubeconfig on the VM can do
anything, and nothing was checked against a benchmark. Production work usually has to
meet a standard. The CIS Kubernetes Benchmark, from the Center for Internet
Security, is consensus guidance for the API server, etcd, the kubelet, and
policies, in two levels, with distribution-specific versions; kube-bench checks
a cluster against it. DISA's Security Technical Implementation Guides (STIGs)
are the US Department of Defense's required configurations, with findings
graded CAT I to III. Both cover the same ground: audit logging on the API server;
no anonymous access; the kubelet's own authentication and authorization, and its
read-only port off; Secrets encrypted at rest (ours are not, P4); etcd on TLS,
with tight file permissions; RBAC to least privilege; Pod Security `restricted`
(P5) and default-deny NetworkPolicies (P11); and the node's own operating system
hardened to its benchmark or STIG too. Choosing a distribution built for it
helps: k3s publishes a CIS hardening guide, and RKE2, its sibling, is built to
pass the CIS Benchmark and has a DISA STIG of its own. Compliance is a process,
not a setting: scan continuously, record each exception and why it was accepted,
and keep the evidence for audits.

