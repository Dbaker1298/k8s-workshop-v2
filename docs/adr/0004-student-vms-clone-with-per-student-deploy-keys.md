---
status: superseded by ADR-0006
---

> Historical. This records how Student VMs cloned the repo while it was private. [ADR 0006](0006-bring-your-own-vm.md) and
> [docs/cluster.md](../cluster.md) describe the setup now.

# Student VMs clone with per-student read-only deploy keys

The student repo is private, so a Student VM needs a GitHub credential to clone it, and
a Student VM's terminal is recorded and kept for a year. The instructor generates one
read-only deploy key per student and installs it on that student's VM, with SSH set to
use `ssh.github.com` on port 443, since the VM has no way out on 22. Students never
type or see a credential to clone. A deploy key reaches this one repo, read only, which
the student can already read.

## Considered options

- **A classic personal access token** - what GitHub documents for outside collaborators
  on an organization's repositories. Rejected because its `repo` scope covers every
  private repo the student can reach, with write, including an employer's, on a VM the
  instructor has root on. Pasted into the wrong place, it is also in the session log.
- **A fine-grained personal access token** - the right scope, but GitHub documents gaps
  for outside collaborators, and each student would still have to create and paste one.
- **One deploy key shared by the cohort** - less to manage, but one leak replaces it for
  everyone, and no single student can be revoked.

## Consequences

- A deploy key is tied to the repo, not a person, so removing a collaborator does not
  revoke it. Keys are removed when a student is revoked and when the workshop closes.
- A deploy key cannot push. A student who wants to keep their work uses their own
  private repo, and their own fine-grained token limited to it.
- Students still type a Docker Hub token, so the rule for any secret on a Student VM is:
  only at a prompt that hides it, never in a command, and never printed.
