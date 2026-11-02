# Session 2: images, registries, and meet the cluster

Session 1 ended with everything on one Student VM, gone when it goes. This
session is half Docker, half Kubernetes. First, images: what they are made of,
how to keep them small and quick to build, and how to push them to a registry a
cluster can pull from. Then the cluster: what it is made of, what you may do on
it, and API running there alone, replaced when you delete it.

These are goals, not a timetable. Do them in the order below. If you fall
behind, jump to the heading the instructor names. By the end, each should be
true of you.

## Before you start

- Clusterboard's images on your Student VM, built by `task up` in Session 1.
  `docker image ls clusterboard` lists them.
- Homework 1, parts 1 and 2, done, with `task seam1` passing. Part 3's size
  table is what *Layers, cache, and size* compares. Without it, use the sizes
  in that section and finish part 3 afterwards.
- A Docker Hub account, made before the session if you can: sign-up checks can
  be slow. If yours fails, use the workshop's fallback repository and lose
  nothing.
- `kubectl`, within one minor version of the cluster's, and the kubeconfig your
  instructor sends. `export KUBECONFIG=<path to it>`, and keep it private: it is
  your credential.
- Commands run from the repo root.

## Goals: images

### Layers, cache, and size

- Read an image as layers with `docker history clusterboard:api-v1.0.0`: one
  line per final-stage instruction, and only one with a size, the binary.
  Explain where the build stage's layers went.
- Compare sizes with `docker image ls clusterboard`. `CONTENT SIZE` is what a
  registry stores and sends, compressed: about 4 MB for API and Worker, 26 MB
  for Web. `DISK USAGE` adds the unpacked copy. (Older Docker shows one `SIZE`,
  unpacked: about 11, 10, and 61 MB.) Compare your homework 1 single-stage
  figures, and say where the rest went.
- Watch the cache. Add a comment to `app/api/main.go`, rebuild with
  `--progress=plain`, and find the `CACHED` steps:

  ```sh
  docker build --progress=plain --build-arg VERSION=v1.0.0 -t clusterboard:api-v1.0.0 app/api
  ```

  `go mod download` is cached; only the source copy and compile rerun. Why:
  a layer is cached until one of its inputs changes, and then every later layer
  is rebuilt.
- Say what `COPY . .` before `go mod download` would cost: every source edit
  would download every dependency again.
- Explain why small images matter beyond disk: how fast a node that has never
  pulled one starts the pod, and how much there is to attack.

### `.dockerignore`

- Read `app/api/.dockerignore`. It ignores everything, then lets back in only
  `go.mod`, `go.sum`, and the `.go` files, leaving the tests out.
- Touch `app/api/router_test.go`, rebuild, and show every step is `CACHED`: the
  test file never reaches the build, so it cannot change the image.
- Read `app/web/.dockerignore`, and say why `node_modules` is kept out: the
  build installs its own, for the image's platform, from `package-lock.json`.
- Explain the build context: everything `docker build` sends to the builder
  before the first line runs, and why a big one slows every build.

### Tags, and why nothing is `latest`

- Explain a tag as a pointer to an image, not the image. `docker tag` an image
  under a second name, and `docker image ls` shows both with one image ID.
- Read the workshop's tags, `api-v1.0.0` and the rest, in
  [docs/images.md](../../docs/images.md), and say why each names its component:
  one repository holds all three.
- Give the two reasons nothing is tagged `latest`: nothing to roll back to, and
  what a node pulls depends on when it pulled.
- Explain a digest: the content hash naming one image exactly, the only
  reference that cannot change under a running workload.

### Push to your own registry

- Push API, Web, and Worker at v1.0.0 to `<your-docker-hub-user>/k8s-workshop`,
  following "Pushing your own images" in [docs/images.md](../../docs/images.md).
  v2.0.0 is homework.
- Check your repository on Docker Hub: three tags, no `latest`.
- Read your pushed image's digest with
  `docker buildx imagetools inspect <your-docker-hub-user>/k8s-workshop:api-v1.0.0`.
- If your Student VM is arm64 (`uname -m` says `aarch64`), rebuild for
  `linux/amd64` before pushing: the cluster's nodes are amd64.
- If your account or push fails, switch to the fallback,
  `platform1298/k8s-workshop`, and carry on. Only the repository changes.
- Pull a tag that does not exist, then a repository that does not exist, and
  read each error:

  ```sh
  docker pull platform1298/k8s-workshop:api-v1.0
  docker pull platform1298/k8s-worksop:api-v1.0.0
  ```

  The first ends `docker.io/platform1298/k8s-workshop:api-v1.0: not found`
  (`manifest unknown` on older Docker): the repository exists, the tag does
  not. Ignore the `no matching manifest` it starts with; the
  end of the line is the answer. The second says `pull access denied ...
  repository does not exist or may require 'docker login'`: Docker Hub will not
  tell a stranger whether a repository it cannot see exists. Logged in, you may
  get `manifest unknown` for both. Later a node makes the same mistake, and
  reports it as `ImagePullBackOff`.

## Goals: the cluster

### Cluster anatomy

- Connect: `kubectl version` shows your kubectl's version and the cluster's;
  `kubectl config view --minify` shows the cluster's address and the namespace
  your kubeconfig names.
- Describe the cluster from [docs/cluster.md](../../docs/cluster.md): three
  nodes, one control plane node and two worker nodes, running RKE2. (A worker
  node is a machine; Worker is a Clusterboard component. They are unrelated.)
- Say what the control plane does and where it runs: the API server every
  `kubectl` command talks to, etcd holding the cluster's state, the scheduler
  picking a node for each pod, and the controllers making what runs match what
  you asked for. Here the control plane node also runs pods, so yours can land
  on any of the three.
- Say what every node runs: the kubelet, which starts and watches the
  containers of pods scheduled there, and **containerd**, which runs them.
- Explain why no node has Docker, yet your Docker-built images run: an image is
  a standard format, and the kubelet talks to the node's runtime through the
  **container runtime interface**. Homework 2 researches the history.
- Say what a **namespace** is, and what yours is for: your own scope on a shared
  cluster, and the boundary your permissions stop at.
- Tell a **pod** from a **container**: the pod is what Kubernetes schedules,
  deletes, and replaces, holding one or more containers. Every pod here holds
  exactly one, which is why the two get confused.

### The RBAC moment

- Ask the cluster for its nodes:

  ```sh
  kubectl get nodes
  ```

  ```
  Error from server (Forbidden): nodes is forbidden: User "system:serviceaccount:<your-namespace>:student" cannot list resource "nodes" in API group "" at the cluster scope
  ```

- Read the error left to right:
  - **`system:serviceaccount:<your-namespace>:student`**: who you are to the
    cluster. Not a person: a ServiceAccount named `student`, in your namespace.
  - **`cannot list`**: the verb. `kubectl get nodes` lists them.
  - **`resource "nodes" in API group ""`**: what you asked for. `""` is the
    core API group.
  - **`at the cluster scope`**: where. Nodes belong to no namespace, and your
    permissions are granted only inside yours.
- Try `kubectl get pods --namespace kube-system`: it fails
  `in the namespace "kube-system"`, not at the cluster scope. The same
  boundary, from the other side.
- Ask what you may do, rather than find out by failing:
  `kubectl auth can-i create deployments` says `yes`, and
  `kubectl auth can-i list nodes` says `no`, after a warning that nodes are not
  namespace scoped.
- Explain why this is not a mistake to fix: on a shared cluster, the boundary
  stops one student deleting another's work. The error names the exact missing
  verb, resource, and scope: what you would need to write a Role allowing it.
  See [ADR 0002](../../docs/adr/0002-shared-cluster-namespace-tenancy.md).

### Deploy API alone, then delete its pod

Work through [k8s/session-02/README.md](../../k8s/session-02/README.md), which
has every command and its output. Along the way:

- Fill in the manifest skeleton's four gaps: replicas, image, port, and
  `NODE_NAME`. Or generate a Deployment with
  `kubectl create deployment --dry-run=client -o yaml` and compare the two.
- Apply the directory, and read `kubectl get pods -o wide`: `kubectl get nodes`
  was Forbidden, yet you see which node your own pod landed on.
- Find containerd in your pod: `kubectl describe pod <the pod>` shows its
  **Container ID** starting `containerd://`, and its **Image ID**, pinned by
  digest. Compare it with the digest from Docker Hub.
- Ask API who is serving, through `kubectl port-forward`, and explain the 503:
  no Db on the cluster yet.
- Delete the pod and watch a new one, with a new name, replace it. Say why the
  port-forward died with the old pod.
- Explain the difference from Session 1: under compose, Docker **restarted** a
  container on the same Student VM. Here a controller **replaced** a pod, and
  the new one could land on any node.

## Planted failures in this session

The first you cause with `docker pull`; the other two come from the skeleton's
gaps filled in wrong, with exact output in the Session 2 README.

| Planted failure | How you meet it                                         | Symptom                                                      | Rung that resolves it        |
| --------------- | ------------------------------------------------------- | ------------------------------------------------------------ | ---------------------------- |
| image-pull      | `docker pull` of a mistyped tag or repository           | `not found`, or `pull access denied`                         | none: `docker pull` says why |
| image-pull      | A mistyped tag or repository in the skeleton's `image:` | `ErrImagePull` and `ImagePullBackOff`, taking turns; no logs | describe (its Events)        |
| crash-loop      | The skeleton's `NODE_NAME` left out                     | `Error` or `CrashLoopBackOff`, the restart count climbing    | logs                         |

For each, write your diagnostic log's three lines: symptom, diagnosis, fix.
Note what image-pull teaches about the ladder's order: `logs` has nothing for a
container that never started, and that silence is the answer. Go back to
`describe`.

## End on the problem Session 3 starts from

- API is on the cluster, replaced when it dies. It is also alone: no Db, so
  every answer is a 503; no Web, so no dashboard; no Kubernetes Service, so the
  only way in is a port-forward to one pod, which dies with that pod.
- Say what Clusterboard needs here to work as it did on your Student VM: every
  component, their configuration, Db's data somewhere that outlives its pod,
  and stable names for components to find each other. That is Session 3.

## Homework

[Homework 2](../homework/hw2.md): push all three images at both versions,
research why the cluster runs containerd and what dockershim was, reproduce the
compose-to-Kubernetes mapping from memory, and find out what this cluster costs
and what destroys it.

## Words to get right

From [CONTEXT.md](../../CONTEXT.md): **image**, **tag**, and **digest** are
three different things. New this session:
**node**, **pod**, **Deployment**, **replica**, **namespace**, **kubeconfig**,
**RKE2**, **containerd**, **container runtime interface**. A node is a machine
of the cluster, never your Student VM. There is still no bare "service": this
session has no Kubernetes Service at all, and `api` in `app/compose.yaml` is a
compose service.
