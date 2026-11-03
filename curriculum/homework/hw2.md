# Homework 2: your images, and the cluster underneath them

After [Session 2](../sessions/session-02.md): one hands-on piece, one from
memory, and two of research. Each names the
[question bank](../interview/question-bank.md) entries it prepares you for: read
them when you finish, and check your answers.

Plan on about three hours. If you have two, push v2.0.0 and write the mapping
table from memory. The research pieces can follow. These hours are a plan,
not a measurement from a cohort.

## 1. Push all three images, at both versions

**Feeds:** D11, P5, P13.

You pushed v1.0.0 in Session 2. Now push v2.0.0 too, following "Pushing your
own images" in [docs/images.md](../../docs/images.md). If your account did not
work in the session, create one now: a Docker Hub account with a public
repository named `k8s-workshop`.

It is done when:

- Your Docker Hub repository has six tags: `api-`, `web-`, and `worker-`, each
  at `v1.0.0` and `v2.0.0`, and no `latest`.
- Each image is built for `linux/amd64`, the cluster's platform:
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

The cluster runs images you built with Docker, yet no node has Docker. Using the
Kubernetes documentation and blog, and containerd's and RKE2's documentation,
write half a page answering:

- What is the **container runtime interface**, and what problem did it solve for
  Kubernetes?
- What is **containerd**, and how is it related to Docker Engine, which you ran
  on your Student VM?
- What was **dockershim**, why did Kubernetes remove it, and in which version?
- What did its removal change for someone who builds images with Docker? For
  someone whose tools ran `docker` on the nodes?
- Why does RKE2 ship containerd rather than Docker?
- On a node with no `docker` command, how would you list its containers? (You
  cannot open a shell on a node, so answer on paper.)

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

## 4. Research: what the cluster costs, and what destroys it

**Feeds:** P10.

[docs/cluster.md](../../docs/cluster.md) gives your cluster's instance type,
region, disk, public address, and Lab Hours, but no prices. Read AWS's published
prices on your laptop: your Student VM's DNS blocks the pricing pages. Answer:

- What does one node cost for an hour of running, with its disk and address? What
  does the whole cluster cost an hour, and for one week of Lab Hours?
- What is the difference between stopping an instance and destroying it? Which
  charges does each end, and which keep running? What is lost when the whole
  cluster is destroyed, and why does that not matter here?
- The cluster stops most nights. What survives a nightly stop, and what does
  not? Think about your pods, your Db's data, and each node's addresses.
- The cluster has one control plane node. Could two of today's nodes join the
  control plane, making three, and at what cost? What would that buy? Keep your
  answer for P10.

Give the source and the date you read each price: a price without both is a
guess.
