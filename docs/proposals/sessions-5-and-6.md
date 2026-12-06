# Proposal: Sessions 5 and 6

> **This is a proposal, not part of the course.** The course is four sessions,
> and everything you need is in them. Nothing here is planned, and nothing in
> the four sessions, their homework, or the question bank depends on it. If you
> are taking the course, you can stop reading.

This document describes two more sessions that could follow Session 4. Each
one would turn questions the course now only discusses into work learners do on
their own cluster. Both follow on from where Session 4 and homework 4 leave off,
and both need something the four sessions cannot provide.

## Session 5: TLS with cert-manager, and packaging with Helm

**What learners could do afterwards.** Serve Clusterboard over HTTPS with a
certificate that cert-manager issues and renews, and explain the chain from
issuer to Certificate to Secret to the Ingress's `tls:` section. Install,
upgrade, and roll back the whole of Clusterboard as one Helm release, with the
differences between environments expressed as values rather than as copied
directories.

**Why it does not fit in the current four.**

- cert-manager needs a session to itself. Its issuer model has several parts:
  an Issuer or ClusterIssuer, the CA behind it, and the Certificate and Secret
  it produces. Each part fails in its own way, and learners need time to watch
  each one fail. Session 4 already covers
  scaling, rollouts, requests and limits, Ingress, planted failures, and the
  architecture whiteboard. Adding TLS would cut it to a demonstration.
- Helm only makes sense to someone who has written the manifests by hand. The
  directories under `k8s/` repeat each other on purpose, because diffing one
  session against the next is how learners see what changed. By the end of
  Session 4 those diffs have taught what they can, and editing the same field
  in several places has become a chore. That is the moment Helm
  lands well. Taught any earlier, it would hide the objects the course exists
  to teach.

**Question-bank entries it turns into hands-on work.**

- **P9**, TLS and certificates: from a described answer to a working
  certificate, with its renewal and its failure modes observed.
- **P13**, the final sentence on varying manifests between environments with
  Kustomize overlays or a Helm chart.
- **D12**'s answer gains a final layer: the same Ingress, now serving HTTPS.

## Session 6: observability, NetworkPolicy, and GitOps with CI/CD

**What learners could do afterwards.** Find out that Clusterboard is unhealthy
from metrics and alerts, before anyone opens the dashboard, including the silent
failure of a stuck Worker. Start the namespace from a default deny, and allow
only the connections the architecture needs. Get a change onto the cluster by
committing it: CI builds and pushes the images, and a GitOps controller applies
the change and reverts any drift.

**Why it does not fit in the current four.** There is no room: each of the three
is a lab in its own right, and Session 4 is full. Three topics in one session
means one working lab each, not full coverage, which is enough to turn each answer
into something the learner has done. More importantly, these are the gaps homework
4's production-readiness memo is built to surface, and the ones we expect learners
to name most. The memo's rules push learners towards them: at least one defect
must not be about a Kubernetes object, and the suggestions include how a change
reaches the cluster and how anyone would find out something was wrong. They belong
after the memo, not before it. Learners write their own fixes first, and then
Session 6 lets them build those fixes and find out whether they hold. Each one
also depends on the rest of the course. NetworkPolicy only makes sense once the
whole architecture, including the Ingress, is running. GitOps is only convincing
once learners have felt the drift between file and cluster that homework 4 part 1
records. And observability needs a running system, with failures worth alerting
on.

**Question-bank entries it turns into hands-on work.**

- **P11**, pod-to-pod traffic: a default deny, the allow rules P11 lists, and its
  follow-up about DNS, all hit for real.
- **P12**, knowing something is wrong: metrics, alerts on symptoms, and the
  heartbeat-age alert for Worker.
- **P13**, commit to cluster: CI, a GitOps controller, and its follow-up about a
  hand-run `kubectl scale` being reverted.
- **P6** and **P7** in part: requests set from metrics over time rather than a
  single `kubectl top`, and the metric an autoscaler would scale on.
- **P4** in part: GitOps forces the question of how Secrets reach the cluster
  when none may be committed.

## What they would need on your own cluster

The course's cluster is the learner's own, so nothing has to be prepared for
them by anyone else. Sessions would still be done as `alex`, bound to the
`edit` role in one namespace, as now: working inside a namespace is part of what
the course teaches. What needs more than `edit` would be installed as `admin`,
by a task the session starts with, as `task cluster:up` installs k3s and its
add-ons now: cert-manager and its issuers, a metrics stack, and a GitOps
controller, each at a pinned version. The `edit` role already lets `alex`
create NetworkPolicies, and k3s enforces them with its built-in network policy
controller.

Two limits would need checking first. Memory: the course asks for 8 GB, and a
metrics stack is the heaviest of the three, so the sessions would choose a
light one, and remove each add-on when its session ends. And trust: the
certificates would come from a private CA that cert-manager runs, not from
Let's Encrypt. A publicly trusted certificate needs public DNS that proves
control of the name, which a VM on a home network or under WSL does not have.
Browsers will warn about the private CA until the learner trusts it, and that
warning is part of the lesson. ACME, and how Let's Encrypt proves a name, stays
where it is now: in P9's model answer, held until after the memo.

## The repository already accommodates them

Adding these sessions means adding files, not restructuring:

- Sessions, homework, and manifests are numbered per session:
  `curriculum/sessions/session-05.md`, `curriculum/homework/hw5.md`, and
  `k8s/session-05/` would sit alongside the existing four.
- `task validate` finds every directory under `k8s/` by itself, so there is no
  list of sessions to update.
- Question-bank tags never change, and a new question takes the next free
  number, so existing homework references stay valid.

Two additions would come with them. The validation gate checks manifests
against Kubernetes' built-in schemas, so it would need the cert-manager and
GitOps custom resource definitions. And a Helm chart is templates, not plain
manifests, so it needs to be rendered with `helm template` before validation.
Wording that fixes the course at four sessions would change only if the
sessions were adopted: the README, including its heading "The four sessions",
`GLOSSARY.md`, homework 4's "the last homework", and ADR 0001's "four-session
budget".
