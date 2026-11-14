# Session 2: images, registries, and meet the cluster

Session 1 ended with everything on one Student VM. This
session is half Docker, half Kubernetes. First, images: what they are made of,
how to keep them small and quick to build, and how to push them to a registry a
cluster can pull from. Then the cluster: what it is made of, what you may do on
it, and API running there alone, replaced when you delete it.

These are goals, not a timetable. Do them in the order below. If you fall
behind, jump to the heading the instructor names.

## Before you start

Open a terminal on your Student VM ([setup guide, step
5](../../docs/student-setup.md#5-open-a-terminal-on-your-student-vm)), and run
every command in this session from the repo root:

```sh
cd ~/k8s-workshop-v2
git pull --ff-only
docker history clusterboard:api-v1.0.0
docker image ls clusterboard
```

- `docker image ls clusterboard` lists Clusterboard's images, built by
  `task up` in Session 1. If it lists none, run `task up` now.
- No Docker Hub account is needed today. You pull from the workshop's public
  repository, `platform1298/k8s-workshop`. Pushing to your own is a follow-up,
  in [Push to your own registry](#push-to-your-own-registry-after-the-session).
- Homework 1 isn't needed today. Do it any time: it is reviewed in a separate
  session.
- `kubectl` and your kubeconfig, both already on your Student VM, with nothing
  to install or export. The kubeconfig is at `~/.kube/config`. Keep it private:
  it is your credential.

## Goals: images

### Layers, cache, and size

- Read an image as layers with `docker history clusterboard:api-v1.0.0`: one
  line per final-stage instruction, and only one with a size, the binary.
- Compare sizes with `docker image ls clusterboard`. `CONTENT SIZE` is what a
  registry stores and sends, compressed: about 4 MB for API and Worker, 26 MB
  for Web. `DISK USAGE` adds the unpacked copy. (Older Docker shows one `SIZE`,
  unpacked: about 11, 10, and 61 MB.) Homework 1, part 3, compares these with
  single-stage builds.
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
- Add a comment to `app/api/router_test.go`, rebuild the same way, and show every step is `CACHED`: the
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

### Read a failed pull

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

### Push to your own registry, after the session

Today you use `platform1298/k8s-workshop`. Once you have a Docker Hub account,
push your own copy, following "Pushing your own images" in
[docs/images.md](../../docs/images.md):

- Push API, Web, and Worker at v1.0.0 to `<your-docker-hub-user>/k8s-workshop`.
  v2.0.0 is homework.
- Check your repository on Docker Hub: three tags, no `latest`.
- Read your pushed image's digest with
  `docker buildx imagetools inspect <your-docker-hub-user>/k8s-workshop:api-v1.0.0`.

## Goals: the cluster

### Cluster anatomy

```mermaid
flowchart TB
  kubectl["kubectl, on your Student VM"] --> apiserver
  subgraph cp["Control plane node"]
    apiserver["API server"]
    etcd[("etcd")]
    scheduler["scheduler"]
    cm["controller-manager"]
    kcp["kubelet + containerd"]
  end
  subgraph w1["Worker node 1"]
    k1["kubelet + containerd"]
  end
  subgraph w2["Worker node 2"]
    k2["kubelet + containerd"]
  end
  subgraph w3["Worker node 3"]
    k3["kubelet + containerd"]
  end
  subgraph w4["Worker node 4"]
    k4["kubelet + containerd"]
  end
  apiserver --- etcd
  scheduler --> apiserver
  cm --> apiserver
  kcp --> apiserver
  k1 --> apiserver
  k2 --> apiserver
  k3 --> apiserver
  k4 --> apiserver
```

Everything talks to the API server, and only the API server talks to etcd.

- Connect: `kubectl version` shows your kubectl's version and the cluster's;
  `kubectl config view --minify` shows the cluster's address and the namespace
  your kubeconfig names.
- Describe the cluster from [docs/cluster.md](../../docs/cluster.md): one
  control plane node and the worker nodes, all running RKE2. (A worker
  node is a machine; Worker is a Clusterboard component. They are unrelated.)
- Say what the control plane does and where it runs: the API server every
  `kubectl` command talks to, etcd holding the cluster's state, the scheduler
  picking a node for each pod, and the controller-manager making what runs
  match what you asked for. Here the control plane node also runs pods, so yours can land
  on any node.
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
- Read [session-2-rbac.yaml](session-2-rbac.yaml): the four objects that make
  your access, exactly as they were created for you, then the `edit` role
  itself, rule by rule. One RoleBinding grants you `edit`, only in your
  namespace.
- Ask what you may do, rather than find out by failing:
  `kubectl auth can-i create deployments` says `yes`, and
  `kubectl auth can-i list nodes` says `no`, after a warning that nodes are not
  namespace scoped. `kubectl auth can-i --list` prints every verb on every
  resource you have.
- Try to read your own RoleBinding: `kubectl get rolebinding` is Forbidden.
  You can't see or change your own permissions.
- Explain why this is not a mistake to fix: on a shared cluster, the boundary
  stops one student deleting another's work. The error names the exact missing
  verb, resource, and scope: what you would need to write a Role allowing it.
  See [ADR 0003](../../docs/adr/0003-shared-private-cluster-through-a-student-vm.md).

### Deploy API alone, then delete its pod

You need two terminals on your Student VM, both in `~/k8s-workshop-v2`.
[k8s/session-02/README.md](../../k8s/session-02/README.md) explains the
manifest, and what each failure looks like.

1. Open `k8s/session-02/api.yaml` and fill in its one TODO, the image:

   ```yaml
             image: "platform1298/k8s-workshop:api-v1.0.0"
   ```

2. Apply it, and watch the pod start. Press Ctrl-C once it is `Running`:

   ```sh
   kubectl apply -f k8s/session-02/
   kubectl get pods --watch
   ```

3. See which node it landed on, and what it logged. `kubectl get nodes` was
   Forbidden, yet you see your own pod's node:

   ```sh
   kubectl get pods -o wide
   kubectl logs deployment/api
   ```

4. Find containerd in your pod: its **Container ID** starts `containerd://`,
   and its **Image ID** ends in the image's digest:

   ```sh
   kubectl describe pod -l app=api
   ```

5. Ask API who is serving. There is no Kubernetes Service yet, so reach the pod
   through kubectl. In the **second terminal**, and leave it running:

   ```sh
   kubectl port-forward deployment/api 8080:8080
   ```

   Back in the first:

   ```sh
   curl -si localhost:8080/api/served-by
   ```

   `503 Service Unavailable` and `Db unavailable` are correct: there is no Db
   on the cluster yet. served-by still names the pod and its cluster node.

6. Delete the pod, and watch a new one, with a new name, replace it. Press
   Ctrl-C once it is `Running`:

   ```sh
   kubectl delete pod -l app=api
   kubectl get pods --watch
   ```

7. Look at the second terminal: the port-forward stopped with
   `lost connection to pod`. It was connected to the pod you deleted, not to
   the Deployment. Start it again there, then ask again:

   ```sh
   curl -si localhost:8080/api/served-by
   ```

   The replica name has changed, and maybe the node.

- Explain the difference from Session 1: under compose, Docker **restarted** a
  container on the same Student VM. Here a controller **replaced** a pod, and
  the new one could land on any node.

## Break it, then fix it

Two **planted failures**, caused on purpose, one at a time. Each command below
changes your running Deployment without touching `api.yaml`, so applying the
file again is the fix. Climb the [diagnostic ladder](../../docs/diagnostic-ladder.md)
for each, and stop at the rung that explains it.

`-l app=api` reaches every pod of API, old and new, so no command needs a pod
name.

### A wrong image: image-pull

1. Point the Deployment at a tag that does not exist, `api-v1.0`, and watch.
   Press Ctrl-C after a few changes of status:

   ```sh
   kubectl set image deployment/api api=platform1298/k8s-workshop:api-v1.0
   kubectl get pods --watch
   ```

   The new pod shows `ErrImagePull`, then `ImagePullBackOff`, taking turns.
   Your old pod stays `Running`: the new one never started, so the Deployment
   never replaced it.

2. **logs**: nothing from the new pod. It never started, so it has no logs,
   and that silence is the clue: go back a rung.

   ```sh
   kubectl logs -l app=api --prefix
   ```

3. **describe**: under the new pod's Events, the reason, the same one
   `docker pull` gave in *Read a failed pull*:

   ```sh
   kubectl describe pod -l app=api
   ```

   ```
   Failed to pull image "platform1298/k8s-workshop:api-v1.0": ... docker.io/platform1298/k8s-workshop:api-v1.0: not found
   ```

4. Fix it, and watch the broken pod go:

   ```sh
   kubectl apply -f k8s/session-02/
   kubectl get pods --watch
   ```

### A missing setting: crash-loop

1. Remove `NODE_NAME` from the Deployment, and watch. Press Ctrl-C once the
   restart count has climbed:

   ```sh
   kubectl set env deployment/api NODE_NAME-
   kubectl get pods --watch
   ```

   The new pod shows `Error`, then `CrashLoopBackOff`, its `RESTARTS` climbing:
   it starts, exits, and is started again. This time your old pod is gone: the
   new one started, and nothing told the Deployment it wasn't working, so it
   replaced the old one. `kubectl get deployment api` shows `0/1`. Session 3's
   readiness probe is what tells it.

2. **logs**: the new pod says why, as API alone did in Session 1:

   ```sh
   kubectl logs -l app=api --prefix
   ```

   ```
   NODE_NAME is not set: it must name the Student VM or the node
   ```

3. Fix it, and watch the broken pod go:

   ```sh
   kubectl apply -f k8s/session-02/
   kubectl get pods --watch
   ```

For each, write your diagnostic log's three lines: symptom, diagnosis, fix.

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

From [GLOSSARY.md](../../GLOSSARY.md): **image**, **tag**, and **digest** are
three different things. New this session:
**node**, **pod**, **Deployment**, **replica**, **namespace**, **kubeconfig**,
**RKE2**, **containerd**, **container runtime interface**. A node is a machine
of the cluster, never your Student VM. There is still no bare "service": this
session has no Kubernetes Service at all, and `api` in `app/compose.yaml` is a
compose service.

## Supplement

Optional, on the Linux machine of your own from Session 1's supplement: [a pod
from the node's side](../supplemental/index.html). You install k3s, so your
own VM is the node, and read API's pod the way the kubelet and containerd see
it: its pod sandbox, the Linux namespaces its containers share, its cgroup, a
restart against a replacement, and then, as the cluster's admin, the
permission behind Session 2's `Forbidden`. WSL and Ubuntu tracks. Set up with
the [supplement setup guide](../../docs/supplement-setup.md), and open it with
`task supplement:open`.
