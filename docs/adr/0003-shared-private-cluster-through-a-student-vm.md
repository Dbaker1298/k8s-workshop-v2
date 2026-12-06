---
status: superseded by ADR-0006
---

> Historical. This records the shared cluster on AWS, reached through Student VMs, that the course first ran on. [ADR 0006](0006-bring-your-own-vm.md) and
> [docs/cluster.md](../cluster.md) describe the setup now.

# One shared private cluster with namespace tenancy, reached only through a Student VM

The cohort shares a single RKE2 cluster on AWS. Each student gets one namespace and a
kubeconfig scoped to it by a namespaced role binding; nobody gets cluster-admin. Each
student also gets a Student VM, which is where they run compose, `kubectl`, and
everything else. Nothing is reachable from the internet, and nobody has SSH: a student
signs in to AWS and opens a terminal on their own Student VM through Session Manager.
We keep the shared cluster because it is the better teacher: students see other
people's pods, learn why namespaces exist, and hit a real permission boundary rather
than a described one. We make it private because a workshop has no need to expose a
cluster, or to ask students to bring and secure a machine of their own.

This replaces ADR 0002. Its tenancy decision stands and is restated here; its access
model, each student's own hardware and an internet-facing cluster, does not.

## Considered options

- **A full cluster per student** - maximum isolation. Rejected on cost and, more
  importantly, on pedagogy: a single-tenant cluster makes namespaces look like
  pointless ceremony and removes any reason to discuss RBAC.
- **Shared cluster with shared admin credentials** - simplest to operate. Rejected
  because any student can then delete another's work, and it forfeits the RBAC lesson.
- **IP-allowlisted SSH for students** - rejected: students have no reason to be on a
  node, and home IP addresses change, so the allowlist becomes ongoing instructor toil.
- **Students bring their own VMs** - the previous model. Rejected because every machine
  differs, and the instructor can neither prepare nor check it before a session.
- **A public Ingress or API behind an allowlist** - rejected for the same toil as
  allowlisted SSH, and it would expose a cluster full of deliberately broken workloads.
- **A public load balancer for the workshop** - it would make the browser's URL look
  like production's. Rejected because it exposes the cluster for the sake of a URL. It
  stays a discussion, in Session 4's LoadBalancer goal and question P8.

## Consequences

- The `Forbidden` error a scoped kubeconfig returns is **used as teaching material**,
  not treated as a misconfiguration to widen. Resist requests to grant broader
  permissions; the error is the lesson.
- Anything a student legitimately needs must be reachable through `kubectl` from the
  Student VM, or through a forward from their laptop to the Student VM or a node.
- **The browser arrives through a forward, so its URL always has a port**, the laptop's
  end of the forward, which the cluster never sees. Session 4 therefore promises one port
  the whole cohort shares, routed by name, rather than no port at all. A forward cannot
  reach Traefik's 443, so TLS stays a question, seen once with `curl` from the Student VM.
- **An Ingress host is `<namespace>.localhost`**, because the browser sends that name
  and resolves it to the laptop. It looks wrong in a manifest, and is deliberate. From
  the Student VM the same name means the VM itself, so `curl` there names a node and
  sets the host: `curl -H "Host: <namespace>.localhost" http://10.200.0.10/`. We chose
  this over a second rule for a public wildcard DNS name, which would repeat every path
  and add a dependency on DNS, in exchange for students seeing DNS at work.
- The private model is a safety and cost decision, not a lesson. Students may mention
  it in an interview, but no session teaches bastions.
- **Terminals on a Student VM are recorded and kept for a year**, and students
  are told so in their setup instructions. Anything that takes a credential on the VM
  has to keep it out of the terminal's output.
- Tenancy is hard to change once a cohort is onboarded, since kubeconfigs are already
  distributed. Decide before Session 1, not during.
- Cluster-scoped exercises are constrained by design. Anything requiring cluster-admin
  is either instructor-demonstrated or moved to the question bank.
- The AWS details, such as instance types, security groups, and the DNS allow-list,
  belong to the instructor's infrastructure repo, `still-learning`, which students
  cannot read. Student-facing documents do not link to it.
