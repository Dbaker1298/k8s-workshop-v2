---
status: accepted
---

# Local-path storage for Db, chosen for the failure it causes

> **Note (2026-12-06):** since [ADR 0006](0006-bring-your-own-vm.md) the course
> runs on k3s, whose default StorageClass is this same local-path provisioner.
> The choice, and the failure it teaches, stand; the RKE2 context below is
> from the course's first cluster.

RKE2 ships no default StorageClass, so the workshop must pick one for Db's
PersistentVolumeClaim. We use Rancher's local-path provisioner, fully aware that it
pins a PersistentVolume to the node that first used it, so a Db pod can run only on
that node: if the node goes, its replacement stays `Pending`. **This failure is the lesson**, not a defect: "my database
is stranded on a worker node" is the moment students understand what a StorageClass
actually decides, and it seeds most of the production-hardening question bank.

## Considered options

- **Longhorn** - real replicated storage, so Db survives node loss. Rejected because
  it removes the failure we want students to hit, and installing and explaining it
  costs session time the four-session budget does not have.
- **Managed Postgres outside the cluster** - the answer we would actually choose in
  production, and the one we want students to *argue for* in an interview. Rejected as
  the workshop default because it removes PersistentVolumeClaims from the curriculum
  entirely, and "work with volumes" is a stated outcome.
- **emptyDir** - data dies with the pod. Rejected: it teaches nothing about claims and
  makes Db's persistence demonstration impossible.

## Consequences

- Anyone who "fixes" this by installing Longhorn, switching to a managed database, or
  adding node affinity to keep Db in one place **destroys a planted failure and a
  curriculum beat.** Do not change the StorageClass without also rewriting Session 3
  and the affected question-bank entries.
- Db is a Deployment, not a StatefulSet. StatefulSets are deliberately left as
  research homework, because the distinction only becomes meaningful to a student who
  has already felt the PersistentVolumeClaim problem.
