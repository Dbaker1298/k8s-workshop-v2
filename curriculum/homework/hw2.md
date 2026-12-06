# Homework 2: your images, and the cluster underneath them

After [Session 2](../sessions/session-02.md): one hands-on piece, one from
memory, and two of research. Each names the
[question bank](../interview/question-bank.md) entries it prepares you for: read
them when you finish, and check your answers.

Plan on about three hours. If you have two, push v2.0.0 and write the mapping
table from memory. The research pieces can follow. These hours are an estimate:
take what you need.

## 1. Push all three images, at both versions

**Feeds:** D11, P5, P13.

Session 2 pushed v1.0.0. Push v2.0.0 beside it, following "Pushing your own
images" in [docs/images.md](../../docs/images.md). If you used the fallback in
Session 2, create a Docker Hub account now, and push both versions to a public
repository named `k8s-workshop`.

It is done when:

- Your Docker Hub repository has six tags: `api-`, `web-`, and `worker-`, each
  at `v1.0.0` and `v2.0.0`, and no `latest`.
- Each image is built for your node's platform, `linux/amd64` or `linux/arm64`
  (`uname -m` says `x86_64` or `aarch64`):
  `docker image inspect --format '{{.Os}}/{{.Architecture}}' <image>` says so
  for each one before you push it.
- Anyone can pull them: `docker logout`, pull one, and log in again.
- You have written down each tag's digest.

Then answer:

- `api-v1.0.0` and `api-v2.0.0` come from the same source. Why do their digests
  differ?
- Rebuild `api-v1.0.0` with `--no-cache`, push it again under the same tag, and
  compare its digest with the one you wrote down. What does that say about what
  a tag promises, and what a digest does?
- Session 4 rolls API from v1.0.0 to v2.0.0 and back. What would the rollback do
  if both had been pushed as `latest`?

## 2. Research: why the cluster has no Docker

**Feeds:** D13, P14.

The cluster runs images you built with Docker, yet it doesn't use Docker: k3s
has its own containerd, beside the Docker on the same VM. Using the Kubernetes
documentation and blog, and containerd's and k3s's documentation, write half a
page answering:

- What is the **container runtime interface**, and what problem did it solve for
  Kubernetes?
- What is **containerd**, and how is it related to Docker Engine, which you ran
  on your own VM in Session 1?
- What was **dockershim**, why did Kubernetes remove it, and in which version?
- What did its removal change for someone who builds images with Docker? For
  someone whose tools ran `docker` on the nodes?
- Why does k3s ship containerd rather than use Docker?
- On a node with no `docker` command, how would you list its containers? Answer
  first, then check on yours: `sudo k3s crictl ps`. At work you rarely have a
  shell on a node; the [supplements](../supplemental/index.html) go further.

Check your evidence: `kubectl describe pod` on your Session 2 pod showed a
**Container ID** and an **Image ID**. Explain both.

## 3. The compose-to-Kubernetes mapping, from memory

**Feeds:** D5.

Without looking, write a two-column table: every part of `app/compose.yaml` on
the left, and what replaces it on the cluster on the right. Include the parts of
a compose service (its `image`, `environment`, `ports`, `restart`,
`healthcheck`, `depends_on`, and scaling), the named volume, the network, and
the password and hostname in `app/.env`.

Then check it:

- Correct the rows Session 2 covered against the table in
  [k8s/session-02/README.md](../../k8s/session-02/README.md).
- Predict the rest, and mark them as predictions. Check them against the full
  table in Session 3's README, and note which you got wrong and why.

Keep the table. An interviewer who asks "how did the compose file map onto
Kubernetes?" wants it said aloud, with the reason for each row.

## 4. Research: what a cluster costs

**Feeds:** P10.

Your cluster costs nothing beyond the machine it runs on, and it is one node:
[docs/cluster.md](../../docs/cluster.md) says what is in it. At work, Clusterboard
would run on a managed cluster from a cloud provider. Price one that could run
it, on that provider's published prices: Amazon EKS, Google GKE, or Azure AKS,
in one region you name. Answer:

- What do you pay for the control plane, an hour, and what for the nodes? Pick
  the smallest nodes that could hold Clusterboard's requests from Session 4,
  and say how many and why. Add disk for Db, and a load balancer for the way in.
- What does that cost for a month, running all the time? And for one evening a
  week, three hours, as you have used yours?
- What does your own VM give you for free that the managed cluster charges for,
  and what does the managed cluster give you that your VM cannot? Think of the
  control plane, a second node, Db's data when a disk fails, and an
  `EXTERNAL-IP`.
- What is the difference between stopping a cloud node and deleting the
  cluster? Which charges does each end, and which keep running? What would
  survive a stop: your pods, Db's data, each node's addresses?
- A managed control plane runs on several machines you never see. What does
  that buy you over your one-node k3s, whose control plane stops when your VM
  does? Keep your answer for P10.

Give the source and the date you read each price: a price without both is a
guess.
