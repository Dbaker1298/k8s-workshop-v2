# Docker + Kubernetes, on your own machine

**Start at the course site: <https://dbaker1298.github.io/k8s-workshop-v2/>.**

A free, self-paced course in four sessions that take one application from
docker-compose to a single-node k3s cluster, both on your own Ubuntu machine or
WSL2. By the end you should be able to say, and defend in an interview:

> I can containerize Clusterboard, run it under compose, and deploy it to
> Kubernetes: expose it, scale it, roll it forward and back, and diagnose it
> when it breaks. I can say what I would not run this way in production. TLS,
> network policy, and a delivery pipeline are arguments here, not labs.

**What the course leaves out.** Your cluster is one node: a dev environment, not
a production-grade cluster. The course does not build or teach high availability
or fault tolerance (several control plane nodes, workers across failure zones,
replicated storage, a tested recovery), nor hardening to a compliance standard
such as the CIS Kubernetes Benchmark or a DISA STIG. You learn to say what those
would take, in an interview (P10, P16, and P17 in the
[question bank](curriculum/interview/question-bank.md)), not to configure them.

You should be comfortable in a terminal and able to read code. You do not need
to have operated Kubernetes. You need Ubuntu 24.04 that you control, with
`sudo`, on its own or under WSL2, with 4 CPUs, 8 GB of memory, and 30 GB of free
disk: the [setup guide](docs/setup.md) gets you from there to a cluster.

New to git? Do the pre-work first,
[Git basics](https://dbaker1298.github.io/k8s-workshop-v2/git-basics/git-basics.html):
about 75 minutes, and every git command the course uses.

## Clusterboard

You will containerize and deploy **Clusterboard**. It is deliberately
self-referential: its dashboard shows which replica answered your request, which
node that replica runs on, and which version it is. Together those three fields
are **served-by**.

Under docker-compose the replica is a container on your machine. On the cluster
it is a pod, and the replica name changes between API's three replicas, and
whenever a pod is deleted and replaced. The dashboard shows you what an
orchestrator adds.

Clusterboard has four components:

| Component  | What it is                                                                       |
| ---------- | -------------------------------------------------------------------------------- |
| **Web**    | React, built and served by nginx. Renders the dashboard.                          |
| **API**    | Go. Records each hit and reports its own served-by identity. The one you scale.   |
| **Worker** | Go. The work no request asks for: every 5 seconds it counts the last minute's hits and writes the result to Db as a heartbeat. Nothing can reach it, so you see it only through its logs and, via API, its heartbeats on the dashboard. |
| **Db**     | Postgres. Stores hits and heartbeats.                                            |

## The four sessions

Each session ends where the next one's problem begins.

1. **Clusterboard in containers, on one machine.** Multi-stage Dockerfiles,
   build, run, logs, exec, port publishing, a named volume for Db, compose
   service DNS, and scaling API to three. It ends when you notice everything
   stops with Docker.
2. **Images, registries, and meet the cluster.** Layers, cache, tags, and pushing
   to your own Docker Hub account. Then your cluster: one node that is also the
   control plane, containerd beside Docker, namespaces and permissions, and
   deploying API alone, then deleting its pod to watch it come back.
3. **All of Clusterboard in Kubernetes.** A Deployment per component, a ConfigMap
   and a Secret in place of compose `environment:`, a PersistentVolumeClaim for
   Db, ClusterIP and NodePort Kubernetes Services, and readiness and liveness
   probes.
4. **Operate it.** Set requests and limits, scale, roll out a new version and
   roll it back, route by path through Traefik (the ingress controller k3s
   bundles), work through planted failures with the diagnostic ladder, and
   whiteboard the architecture as in an interview.

Each session's goals are bullet points, not a timetable, in
[curriculum/sessions/](curriculum/sessions/). Homework, in
[curriculum/homework/](curriculum/homework/), follows every session, and each
piece feeds the [question bank](curriculum/interview/question-bank.md): the
questions an interviewer will ask about this project, each with a weak answer
and the follow-up. Dev-environment questions include a model answer; the
production ones are in [their own file](curriculum/interview/production-answers.md),
to open after homework 4's memo. It all builds towards your
[project story](curriculum/interview/project-story.md), the three minutes you
fill in to explain this project in an interview.

From Session 2 the cluster pulls Clusterboard's images from Docker Hub: your own
repository, or the course's fallback. [docs/images.md](docs/images.md) covers
the tags, pushing your own, why nothing is tagged `latest`, and the image
references the manifests use.

Stuck? Ask in [Discussions](https://github.com/Dbaker1298/k8s-workshop-v2/discussions/categories/q-a),
with the command you ran and everything it printed. Discussions are public:
leave out any password or token, such as Db's password, which some commands
print.

## Two choices that look like mistakes

Both are deliberate. Please don't "fix" them.

- **Db uses local-path storage.** Its PersistentVolume is pinned to one node, so
  Db can run only there: if that node goes out of use, Db's replacement stays
  `Pending`. That stranded database is one of the lessons. See
  [ADR 0001](docs/adr/0001-local-path-storage-for-postgres.md).
- **NodePort comes before Ingress.** A NodePort Kubernetes Service exposes
  Clusterboard first because it shows exactly how traffic reaches a pod.
  Ingress, through Traefik, comes later, in Session 4.

Your cluster is your own, but you work in it as `alex`, scoped to one namespace,
as you would on a shared cluster at work; an `admin` context is there for the
supplements. [docs/cluster.md](docs/cluster.md) describes it, and
[ADR 0006](docs/adr/0006-bring-your-own-vm.md) says why the course runs on your
own machine.

When something on the cluster breaks, as it will, sometimes on purpose, climb
[the diagnostic ladder](docs/diagnostic-ladder.md): the same six commands, in
the same order, every time.

## Words matter here

Docker and Kubernetes use the same words for different things.
[GLOSSARY.md](GLOSSARY.md) is the course's glossary. Its most important rule:
there is no bare "service", only a **compose service** or a
**Kubernetes Service**.

## Getting started

Follow the [setup guide](docs/setup.md). It installs Docker, kubectl, Task, and
the GitHub CLI, one command at a time with a check after each, then forks and
clones this repo and makes your cluster with `task cluster:up`. In your clone:

```sh
cd ~/k8s-workshop-v2
task
```

`task up` then runs Clusterboard under compose. Open `http://localhost:8000`
([Open a page in your browser](docs/setup.md#open-a-page-in-your-browser)): the
dashboard shows which container served the page, which machine it ran on, its
version, and the hit count, which goes up as you refresh. On the cluster the same
fields name a replica and its node. Web forwards `/api/` to API, so
`curl localhost:8000/api/served-by` asks API the same question from the command
line. The first `task up` writes your Db password to `app/.env`, which is
gitignored so credentials are never committed.

The ones you use. `task` on its own lists the rest, which keep the repo itself
checked:

| Command         | What it does                                          |
| --------------- | ----------------------------------------------------- |
| `task up`       | Run the compose stack                                 |
| `task down`     | Stop the compose stack and delete its named volumes   |
| `task seam1`    | Seam 1: the smoke test, run against the compose stack |
| `task seam1:v2` | Seam 1 again, with every component built as v2.0.0    |
| `task hooks`    | Install the gitleaks pre-commit hook                  |
| `task cluster:up`   | Make, or repair, your one-node k3s cluster        |
| `task clear`    | Empty your namespace, keeping your access             |
| `task break:warm-up`, `task break:round`, `task break:answer` | Break Clusterboard without saying how, then name what broke |
| `task supplement:check` | On your own VM: is it ready for the [supplements](docs/supplement-setup.md)? |
| `task supplement:open`  | On your own VM: open the supplements in your browser  |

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
GLOSSARY.md   The glossary
```

The directories under `k8s/` repeat a lot of YAML on purpose: diffing one
session's manifests against the next shows exactly what changed and why.

## License

[MIT](LICENSE), copyright Still Learning LLC. The agent skills in
`.agents/skills/` come from [Dbaker1298/skills](https://github.com/Dbaker1298/skills)
and keep their own MIT license and copyright notices, in
[`.agents/skills/LICENSE`](.agents/skills/LICENSE).
