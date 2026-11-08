---
status: superseded by ADR-0003
---

> Historical. This records the first design, on a three-node cluster with compose
> on each student's own hardware. [docs/cluster.md](../cluster.md) describes the
> cluster you use, and ADR 0003 how you reach it.

# One shared cluster with namespace-per-student tenancy, and no student SSH

The cohort shares a single three-node RKE2 cluster. Each student gets one namespace and
a kubeconfig scoped to it by a namespaced role binding; nobody gets cluster-admin and
**no student gets SSH to a node at all**. Isolation where students break things most
(compose, Session 1) is handled instead by giving each student their own compose VM on
their own hardware. We chose this over per-student clusters because a shared cluster is
the better teacher: students see other people's pods, learn why namespaces exist, and
hit a real permission boundary rather than a described one.

## Considered options

- **A full cluster per student** - maximum isolation. Rejected on cost and, more
  importantly, on pedagogy: a single-tenant cluster makes namespaces look like
  pointless ceremony and removes any reason to discuss RBAC.
- **Shared cluster with shared admin credentials** - simplest to operate. Rejected
  because any student can then delete another's work, and it forfeits the RBAC lesson.
- **IP-allowlisted SSH for students** - rejected twice over: students have no reason to
  be on a node, and home IP addresses change, so the allowlist becomes ongoing
  instructor toil.

## Consequences

- The `Forbidden` error a scoped kubeconfig returns is **used as teaching material**,
  not treated as a misconfiguration to widen. Resist requests to grant broader
  permissions; the error is the lesson.
- Node-level access is closed to the public internet and reached over a private
  overlay network, with cloud firewall rules as a second layer. Anything a student
  legitimately needs must therefore be reachable through kubectl.
- Tenancy is hard to change once a cohort is onboarded, since kubeconfigs are already
  distributed. Decide before Session 1, not during.
- Cluster-scoped exercises are constrained by design. Anything requiring cluster-admin
  is either instructor-demonstrated or moved to the question bank.
