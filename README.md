# Docker + Kubernetes Workshop

Four sessions that take one application from docker-compose on a single VM to a
shared Kubernetes cluster. By the end you should be able to say, and defend
in an interview:

> I can containerize Clusterboard, run it under compose, and deploy it to
> Kubernetes: expose it, scale it, roll it forward and back, and diagnose it
> when it breaks. I can say what I would not run this way in production. TLS,
> network policy, and a delivery pipeline are arguments here, not labs.

You should be comfortable in a terminal and able to read code. You do not need
to have operated Kubernetes. Docker experience helps: Session 1 is a working
session, not an install clinic. Run `docker run --rm hello-world` on your
Student VM before the first call.

## Clusterboard

You will containerize and deploy **Clusterboard**. It is deliberately
self-referential: its dashboard shows which replica answered your request, which
node that replica runs on, and which version it is. Together those three fields
are **served-by**.

Under docker-compose everything runs on your Student VM, so the node column shows
one value. On the cluster it shows three, and the replica name changes whenever
a pod is deleted. The dashboard shows you what an orchestrator adds.

Clusterboard has four components:

| Component  | What it is                                                                       |
| ---------- | -------------------------------------------------------------------------------- |
| **Web**    | React, built and served by nginx. Renders the dashboard.                          |
| **API**    | Go. Records each hit and reports its own served-by identity. The one you scale.   |
| **Worker** | Go. The work no request asks for: every 5 seconds it counts the last minute's hits and writes the result to Db as a heartbeat. Nothing can reach it, so you see it only through its logs and, via API, its heartbeats on the dashboard. |
| **Db**     | Postgres. Stores hits and heartbeats.                                            |

## The four sessions

Each session ends where the next one's problem begins.

1. **Clusterboard in containers, on one VM.** Multi-stage Dockerfiles, build,
   run, logs, exec, port publishing, a named volume for Db, compose service DNS,
   and scaling API to three. It ends when you notice everything dies with the
   Student VM.
2. **Images, registries, and meet the cluster.** Layers, cache, tags, and pushing
   to your own Docker Hub account. Then the cluster: the control plane and worker
   nodes, containerd instead of Docker, namespaces, and deploying API alone, then
   deleting its pod to watch it come back.
3. **All of Clusterboard in Kubernetes.** A Deployment per component, a ConfigMap
   and a Secret in place of compose `environment:`, a PersistentVolumeClaim for
   Db, ClusterIP and NodePort Kubernetes Services, and readiness and liveness
   probes.
4. **Operate it.** Scale, roll out a new version and roll it back, set requests
   and limits, route by path through Traefik (the ingress controller RKE2
   bundles), work through planted failures with the diagnostic ladder, and
   whiteboard the architecture as in an interview.

Each session's goals are bullet points, not a timetable, in
[curriculum/sessions/](curriculum/sessions/). Homework, in
[curriculum/homework/](curriculum/homework/), follows every session, and each
piece feeds the [question bank](curriculum/interview/question-bank.md): the
questions an interviewer will ask about this project, each with a weak answer
and the follow-up. Dev-environment questions include a model answer. The
production ones arrive after homework 4's memo. It all builds towards your
[project story](curriculum/interview/project-story.md), the three minutes you
fill in to explain this project in an interview.

From Session 2 the cluster pulls Clusterboard's images from Docker Hub: your own
repository, or the workshop's fallback. [docs/images.md](docs/images.md) covers
the tags, pushing your own, why nothing is tagged `latest`, and the image
references the manifests use.

## Two choices that look like mistakes

Both are deliberate. Please don't "fix" them.

- **Db uses local-path storage.** Its PersistentVolume is pinned to one node, so
  if the Db pod is rescheduled to another node it cannot start. That stranded
  database is one of the lessons. See
  [ADR 0001](docs/adr/0001-local-path-storage-for-postgres.md).
- **NodePort comes before Ingress.** A NodePort Kubernetes Service exposes
  Clusterboard first because it shows exactly how traffic reaches a pod.
  Ingress, through Traefik, comes later, in Session 4.

The cluster is shared: you get one namespace, a kubeconfig scoped to it, and no
SSH to any node. See [ADR 0003](docs/adr/0003-shared-private-cluster-through-a-student-vm.md).
[docs/cluster.md](docs/cluster.md) describes the cluster and how it is built.

When something on the cluster breaks, as it will, sometimes on purpose, climb
[the diagnostic ladder](docs/diagnostic-ladder.md): the same six commands, in
the same order, every time.

## Words matter here

Docker and Kubernetes use the same words for different things.
[CONTEXT.md](CONTEXT.md) is the workshop's glossary. Its most important rule:
there is no bare "service", only a **compose service** or a
**Kubernetes Service**.

## Getting started

Start with the [student setup guide](docs/student-setup.md). It takes about 15
minutes, on your laptop, and gets you a terminal on your Student VM. Every terminal
there is recorded and kept for a year, so read its rule for secrets first.

Your Student VM already has every tool the workshop uses, your kubeconfig, and a
read-only deploy key for this repo, with SSH set to reach GitHub at `ssh.github.com`
on port 443. So the clone asks you for nothing:

```sh
git clone git@github.com:Dbaker1298/k8s-workshop-v2.git
cd k8s-workshop-v2
task
```

A push to this repo will be refused. The guide shows how to keep your work in a
private repo of your own.

`task up` then runs Clusterboard on your Student VM. Start its
[forward](docs/browser-access.md) and open `http://localhost:18000` in a browser: the
dashboard shows which container served the page, which Student VM it ran on, its
version, and the hit count, which goes up as you refresh. On the cluster the same
fields name a replica and its node. Web forwards `/api/` to API, so
`curl localhost:8000/api/served-by` on your Student VM asks API the same question
from the command line. The first `task up` writes your Db password to `app/.env`,
which is gitignored so credentials are never committed.

Go downloads the exact toolchain pinned in the `go.mod` files on first use.
`task lint`, `task secrets`, and `task hooks` build the pinned tools into `.bin/`
the first time.

`task` on its own lists every command. The main ones:

| Command           | What it does                                          |
| ----------------- | ----------------------------------------------------- |
| `task env`        | Write `app/.env`: hostname and a random Db password   |
| `task build`      | Build the Clusterboard images                         |
| `task up`         | Run the compose stack                                 |
| `task down`       | Stop the compose stack and delete its named volumes   |
| `task seam1`      | Seam 1: the smoke test, run against the compose stack |
| `task seam1:v2`   | Seam 1 again, with every component built as v2.0.0    |
| `task seam2`      | Seam 2: the Go tests for API and Worker               |
| `task test`       | Run both seams, Seam 1 at v1.0.0 and v2.0.0           |
| `task validate`   | Schema-check and dry-run the Kubernetes manifests     |
| `task publish`    | Build the images for amd64 and arm64 and push them    |
| `task lint`       | Every lint stage: `lint:go`, `lint:web`, `lint:infra` |
| `task lint:go`    | Build, lint, and vulnerability-scan the Go code       |
| `task lint:web`   | Typecheck, lint, build, and audit Web                 |
| `task lint:infra` | Lint the workflows, shell scripts, and Dockerfiles    |
| `task fmt`        | Format the Go code with gofumpt                       |
| `task secrets`    | Scan the git history for committed secrets            |
| `task hooks`      | Install the gitleaks pre-commit hook                  |

## Repository layout

```
app/          Clusterboard source: web, api, worker, db
k8s/          Kubernetes manifests, one standalone directory per session
curriculum/   Session goals, homework, and interview materials
docs/adr/     Architecture decision records
scripts/      The scripts behind the tasks
tools/        Pinned versions of actionlint, golangci-lint, govulncheck, gitleaks, and
              kubeconform, and in tools/images/ the pinned images of the other
              linters, the browser, and the k3s API server the manifests dry-run against
.githooks/    The gitleaks pre-commit hook
CONTEXT.md    The glossary
```

The directories under `k8s/` repeat a lot of YAML on purpose: diffing one
session's manifests against the next shows exactly what changed and why.
