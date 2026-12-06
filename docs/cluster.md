# Your cluster

From Session 2 on, your own VM is also a Kubernetes cluster of one node, made by
`task cluster:up` ([setup, step 8](setup.md#8-make-your-cluster)). Building it
is not part of the course: none of it is taught in a session. It is described so
you know where your workload runs, and why some things behave as they do.

## What it is

- **k3s**, a small Kubernetes distribution, at the version pinned in
  `scripts/cluster-up.sh`, running as the systemd service `k3s`. Your own VM is
  the control plane and the only node at once, so every pod runs on it and
  Clusterboard's node column shows its name.
- **containerd** as the container runtime: k3s's own, not Docker's. Your own VM
  runs both, side by side. An image you build with Docker isn't in k3s's
  containerd until a registry gives it to the node, which is why Session 2
  pushes images to Docker Hub.
- **local-path** as the default StorageClass, which keeps each PersistentVolume
  in a directory on the node. See
  [ADR 0001](adr/0001-local-path-storage-for-postgres.md) for why.
- **Traefik**, the ingress controller k3s bundles, listening on ports 80 and
  443 of the node itself: `cluster/traefik-config.yaml` runs it on the node's
  network. Under WSL, that is what lets a Windows browser reach it. Its own
  dashboard and metrics take ports 9000 and 9100.
- **metrics-server**, so `kubectl top` works.
- **No ServiceLB.** k3s's stand-in for a cloud load balancer is off
  (`cluster/k3s-config.yaml`), so a Kubernetes Service of type `LoadBalancer`
  waits for an address that never comes, as it would on a cluster with no cloud
  behind it. Traefik's own Service shows `<pending>` for the same reason.

## What you get

Your kubeconfig, `~/.kube/config`, has two contexts:

- **`alex`, the current one.** It is the ServiceAccount `student` in the
  namespace `alex`, with Kubernetes' built-in `edit` role there and nowhere else.
  In `alex` you can create and delete any workload, ConfigMap, Secret,
  PersistentVolumeClaim, Kubernetes Service, or Ingress. Nothing outside it is
  yours to read or change, so `kubectl get nodes` is Forbidden: Session 2 is
  about why.
  [`session-2-rbac.yaml`](../curriculum/sessions/session-2-rbac.yaml) holds the
  objects behind it. One Secret is not yours to delete: `student-token` holds the
  credential the context uses. If you delete it, `task cluster:up` makes it
  again.
- **`admin`, k3s's administrator.** It can do anything. Lessons use `alex`, so
  your work hits the same limits it would on a shared cluster. The
  supplements work as the administrator. For one command, add
  `--context admin`.

The namespace `alex` has Pod Security `baseline` enforced: a privileged pod, or
one that mounts a node's filesystem or joins its network, is refused. Each would
step past the namespace boundary onto the node.

## Why a cluster of your own

The course first ran with a cohort sharing one five-node cluster on AWS, each
student in a namespace. [ADR 0006](adr/0006-bring-your-own-vm.md) explains why
it now runs on your own VM, and what changed in the lessons because of it.
