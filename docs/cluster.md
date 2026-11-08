# Appendix: the workshop cluster

The cluster you use from Session 2 is built before the workshop and torn down
after it. Building it is not part of the course: none of this is taught in a
session or needed for the course outcome. It is described so you can talk about
where your workload ran, and because one research homework asks about it.

## What it is

- **Five nodes** on AWS, each a `c6a.2xlarge` instance (8 vCPUs, 16 GiB of
  memory), running Rocky Linux 9: one control plane node and four worker nodes
  (not Worker, the Clusterboard component). The control plane node also runs
  workloads, so your pods can land on any node, and Clusterboard's node column
  shows where each one did.
- **Region `us-east-1`**, with every node in one Availability Zone.
- **One 40 GiB `gp3` disk** on each node, encrypted.
- **One public IPv4 address** on each node, for its outbound traffic only.
  Nothing on the internet can use it to reach the node.
- **Lab Hours**, New York time, only within the workshop's dates: the nodes and
  every Student VM start Monday to Friday at 17:00, and stop Sunday to Thursday
  at 23:00. So they run each weekday evening, and straight through from Friday
  17:00 to Sunday 23:00. They also start when the workshop's dates open, and
  stop when they close, whatever the time.
- **RKE2**, with containerd as the container runtime. No node has Docker.
- **local-path** as the default StorageClass, which pins each PersistentVolume to
  one node. See [ADR 0001](adr/0001-local-path-storage-for-postgres.md) for why.
- **Traefik**, the ingress controller RKE2 bundles, on ports 80 and 443 of every
  node.

## How it is built

Terraform creates the nodes, the private network they share with the Student
VMs, and the security groups. On first boot each node installs RKE2. The
instructor then installs local-path, runs a checklist against the cluster, and
gives each of you a namespace, with a kubeconfig placed on your Student VM. One
change to the instructor's configuration destroys it all, so every cohort gets a
fresh cluster. Built from nothing, all five nodes were ready 15 minutes after that
change, and 30 Student VMs were online at 11 minutes (rehearsal, 2026-11-04).

## What you get, and what you don't

- **One namespace and one kubeconfig scoped to it.** In your namespace you can
  create and delete any workload, ConfigMap, Secret, PersistentVolumeClaim,
  Kubernetes Service, or Ingress. Nothing outside it is yours to read or change.
  One Secret is not yours to delete: `student-token` holds the credential your
  kubeconfig uses, and deleting it locks you out of your namespace.
- **Pod Security `baseline`, enforced in your namespace.** A privileged pod, or
  one that mounts a node's filesystem or joins its network, is refused: each
  would step past the namespace boundary onto the node.
- **A terminal on your Student VM, through Session Manager.** You sign in to AWS
  and open it from your laptop, as in
  [the setup guide](student-setup.md). `kubectl` and your kubeconfig are already
  there.
- **The Kubernetes API, NodePorts, and ports 80 and 443, from your Student VM
  only.** `kubectl` and `curl` reach them directly. Your browser arrives through
  [a forward](browser-access.md), to port 80 or a NodePort.
- **No shell on any node, and nothing reachable from the internet.**

[ADR 0003](adr/0003-shared-private-cluster-through-a-student-vm.md) explains why
the cluster is shared and private, and why your access stops where it does.
