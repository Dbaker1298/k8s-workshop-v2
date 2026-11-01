# Appendix: the workshop cluster

The cluster you use from Session 2 is built before the workshop and torn down
after it. Building it is not part of the course: none of this is taught in a
session or needed for the course outcome. It is described so you can talk about
where your workload ran, and because one research homework asks about it.

## What it is

- **Three nodes** on Vultr, each a `vc2-4c-8gb` instance (4 vCPUs, 8 GB of
  memory), running openSUSE Leap 16: one control plane node and two worker
  nodes (not Worker, the Clusterboard component). The control plane node also
  runs workloads, so your pods can land on any of the three and Clusterboard's
  node column can show three values.
- **RKE2**, with containerd as the container runtime. No node has Docker.
- **local-path** as the default StorageClass, which pins each PersistentVolume to
  one node. See [ADR 0001](adr/0001-local-path-storage-for-postgres.md) for why.
- **Traefik**, the ingress controller RKE2 bundles, on ports 80 and 443 of every
  node.

## How it is built

Terraform creates the nodes, a private network between them, and a cloud
firewall. On first boot each node installs RKE2 and configures its own security.
The instructor then installs local-path, runs a checklist against the cluster,
and issues each of you a namespace and a kubeconfig. One command destroys it
all, so every cohort gets a fresh cluster.

## What you get, and what you don't

- **One namespace and one kubeconfig scoped to it.** In your namespace you can
  create and delete any workload, ConfigMap, Secret, PersistentVolumeClaim,
  Kubernetes Service, or Ingress. Nothing outside it is yours to read or change.
- **Pod Security `baseline`, enforced in your namespace.** A privileged pod, or
  one that mounts a node's filesystem or joins its network, is refused: each
  would step past the namespace boundary onto the node.
- **No SSH to any node.** Port 22 is closed to the internet. The instructor
  reaches the nodes over a private network students are not on.
- **The Kubernetes API, NodePorts, and ports 80 and 443 are open to the
  internet,** which is how your kubeconfig and browser reach the cluster.

[ADR 0002](adr/0002-shared-cluster-namespace-tenancy.md) explains why the cluster
is shared, and why your access stops where it does.
