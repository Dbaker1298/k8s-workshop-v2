---
status: accepted
---

# Each learner brings their own VM, and runs a one-node k3s on it

The course first ran as a live workshop. The cohort shared a five-node RKE2
cluster on AWS, each student in a namespace, reached only through a Student VM
(ADR 0003), which cloned this repo with a deploy key (ADR 0004). The lessons were
adapted to that cluster (ADR 0005). That AWS setup was torn down when the
workshop closed, and the repo is now public, for anyone to work through alone.

So each learner brings their own VM: Ubuntu 24.04, on its own or under WSL, with
4 CPUs and 8 GB. Docker Engine runs Session 1's compose, and from Session 2 a
one-node k3s, made by `task cluster:up`, is their cluster. They fork the repo to
keep their work.

## Decisions

- **k3s, not kind or minikube.** k3s bundles what the lessons use: Traefik with
  the `traefik` IngressClass, the `local-path` StorageClass (ADR 0001), and
  metrics-server, so the manifests work unchanged. It runs as a systemd service,
  which Ubuntu 24.04 under WSL now has too, so both tracks set up the same way.
  The supplements already used it.
- **ServiceLB off, Traefik on the node's network, on 80 and 443.** Session 4's
  lesson is a LoadBalancer that never gets an address, which ServiceLB would give
  it. With ServiceLB off, Traefik would have no port 80 either, so
  `cluster/traefik-config.yaml` runs it with `hostNetwork`, listening on 80 and
  443 as RKE2 ran it on every node. hostPorts were tried first and work on
  Ubuntu, but a hostPort is an iptables rule with no listening socket, and WSL's
  default NAT networking passes a port to Windows only when something listens on
  it: a Windows browser couldn't reach the Ingress. With `hostNetwork` it can.
- **Learners work as `alex`, not as the administrator.** `task cluster:up`
  applies the namespace `alex` and its `edit` RoleBinding from
  `session-2-rbac.yaml`, and makes a context for its ServiceAccount the current
  one. Session 2 teaches through the Forbidden errors a shared cluster gives, and
  every learner seeing the same names keeps recorded output true. The `admin`
  context stays, for the supplements.
- **A kubectl of the learner's own.** k3s's linked kubectl reads
  `/etc/rancher/k3s/k3s.yaml` unless `KUBECONFIG` is set, so the `alex` context
  would never apply. The setup guide installs kubectl from pkgs.k8s.io first, and
  `task cluster:up` removes a leftover link.
- **A fork, not a collaborator invite or a deploy key.** The repo is public:
  anyone can clone it, and a fork is where their work goes.

## Consequences

- One node, not five. Lessons that need a second node, such as stranding Db's
  volume on another node, are reworked to show the same failure on one (#80).
- No instructor. Failures the instructor planted in Sessions 3 and 4 become
  scripts the learner runs (#80).
- A learner's browser reaches pages directly on an Ubuntu desktop, through WSL's
  localhost forwarding (tested under NAT networking, from Edge on Windows), or
  through an SSH tunnel to a VM with no desktop. Nothing forwards through AWS.
- Traefik runs as root with only `NET_BIND_SERVICE`, on the node's network. On a
  learner's own one-user VM that is no wider than the `admin` context they hold
  anyway.
- ADRs 0003, 0004 and 0005 are superseded. ADR 0005's lesson changes that
  depended on the private five-node cluster are revisited in #80.
