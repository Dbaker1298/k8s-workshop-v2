# Clusterboard's images

Under compose, Clusterboard's images are built by Docker on your own VM and
never leave it. Your cluster runs on the same machine, but cannot use them
there: k3s runs containers with its own containerd, which has its own images.
So from Session 2 every image lives in a registry: your own Docker Hub
repository, or the course's fallback repository if yours is not working.

## Tags

One Docker Hub repository holds all three built components, so each tag names
the component, then its version:

| Component  | v1.0.0          | v2.0.0          |
| ---------- | --------------- | --------------- |
| **API**    | `api-v1.0.0`    | `api-v2.0.0`    |
| **Web**    | `web-v1.0.0`    | `web-v2.0.0`    |
| **Worker** | `worker-v1.0.0` | `worker-v2.0.0` |

Db is not built here. It runs the official `postgres` image, pinned by digest in
`app/compose.yaml`.

v2.0.0 is the same source code as v1.0.0. Only the version stamped in at build
time differs, and the dashboard shows each in its own colour: purple for v1.0.0,
olive for v2.0.0. API's version is the large panel at the top; Worker's and
Web's are smaller badges in the same colours, in Worker's section and at the
bottom. In Session 4's rolling update you watch the colour change as you
refresh, and change back when you roll back.

## Why nothing is tagged `latest`

`latest` is not special. It is just the tag Docker uses when you give none, and
means "whatever was pushed last under this name", not "the newest version". This
course never pushes it, for two reasons:

- **It leaves nothing to roll back to.** Push v2.0.0 as `latest` over v1.0.0 as
  `latest`, and v1.0.0 no longer has a name. A rollback returns the Deployment
  to a pod template that still says `latest`, which now means v2.0.0.
- **It makes pull behaviour surprising.** For `latest`, Kubernetes defaults to
  pulling every time a pod starts, so each pod gets whatever `latest` meant then.
  Pods of one Deployment started before and after a push run different images
  under the same name, and scaling up or rescheduling quietly upgrades a pod.

A version tag fixes both, but is still only a pointer: someone could push a
different image under `api-v1.0.0`. For any tag but `latest`, Kubernetes
defaults to pulling only when the node lacks the image, so a node that pulled
before the push keeps the old image and one that pulled after runs the new one.
Which image a pod runs then depends on its node. The one reference that cannot
change under a running workload is the image's **digest**, and pinning by digest
is the production answer. See [GLOSSARY.md](../GLOSSARY.md) for tag versus digest.

## Pushing your own images

You push v1.0.0 in Session 2, and v2.0.0 in HW2. You need a free Docker Hub
account. The first push makes a repository named `k8s-workshop`, public unless
you changed Docker Hub's default: keep it public, so your cluster can pull from
it without logging in. Set your username once:

```sh
DOCKER_USER=your-docker-hub-user
docker login -u "$DOCKER_USER"
```

At the password prompt, paste a Docker Hub personal access token, not your
account password: in Docker Hub, **Account settings > Personal access tokens**,
with Read & Write access. Docker keeps what you enter in `~/.docker/config.json`
on your own VM, and a token, unlike your password, can be revoked on its
own. Revoke it when you finish the course.

`task up` has already built v1.0.0 of each image, named after the tag it will
be pushed under, in a local repository called `clusterboard` (or `IMAGE_REPO` in
`app/.env`, if set). A tag is only a pointer, so to push under your own name, add
a second pointer to the same image and push that:

```sh
docker image ls clusterboard
for c in api web worker; do
  docker tag "clusterboard:$c-v1.0.0" "$DOCKER_USER/k8s-workshop:$c-v1.0.0"
  docker push "$DOCKER_USER/k8s-workshop:$c-v1.0.0"
done
```

v2.0.0 needs its own build, because the version is baked in at build time:

```sh
for c in api web worker; do
  docker build --build-arg VERSION=v2.0.0 -t "$DOCKER_USER/k8s-workshop:$c-v2.0.0" "app/$c"
  docker push "$DOCKER_USER/k8s-workshop:$c-v2.0.0"
done
```

Check your repository's page on Docker Hub shows the six tags, and no `latest`.

You build on your own VM, which is also your cluster's node, so what you build
is for the node's platform, amd64 or arm64, and runs there as it is.

Compose can do this in fewer commands. Set
`IMAGE_REPO=$DOCKER_USER/k8s-workshop` in `app/.env`, then
`docker compose -f app/compose.yaml build` and
`docker compose -f app/compose.yaml push` build and push all three. Add
`API_VERSION`, `WEB_VERSION`, and `WORKER_VERSION` for v2.0.0. Do it by hand
first: an interviewer will ask about the commands above.

## The fallback repository

Every tag above is published to
[`platform1298/k8s-workshop`](https://hub.docker.com/r/platform1298/k8s-workshop),
for amd64 and arm64, and anyone can pull it without logging in. If your account
or push fails, as Docker Hub's sign-up checks and pull rate limits make likely
for someone, use it and carry on. You are never blocked on your own push.

```sh
docker pull platform1298/k8s-workshop:api-v1.0.0
```

The course's maintainer publishes it with `task publish`, which builds each
image for both platforms, pushes it, and checks every tag pulls without logging
in. It never pushes `latest`, and fails if the repository has one. It leaves a
published tag alone, since someone may be running it, unless run with
`REPUBLISH=1`: only for a fix that changes nothing a lesson relies on, such as
the wording of an error message.

## Image references

Every Kubernetes manifest from Session 2 on refers to an image in exactly this
form, and nothing else about the reference changes:

```
<repository>:<component>-<version>
```

| Part             | Value                                                                  |
| ---------------- | ---------------------------------------------------------------------- |
| `<repository>`   | `your-docker-hub-user/k8s-workshop`, or `platform1298/k8s-workshop`    |
| `<component>`    | `api`, `web`, or `worker`                                              |
| `<version>`      | `v1.0.0`, or `v2.0.0` for the rolling update                           |

So `platform1298/k8s-workshop:api-v1.0.0` is API at v1.0.0 from the fallback
repository, and using your own images changes only the repository.
