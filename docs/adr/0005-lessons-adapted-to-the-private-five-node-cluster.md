---
status: superseded by ADR-0006
---

> Historical. This records how the lessons were adapted to the shared five-node cluster. [ADR 0006](0006-bring-your-own-vm.md) and
> [docs/cluster.md](../cluster.md) describe the setup now.

# Lessons adapted to a private five-node cluster

Moving from three internet-facing nodes to five private ones, for up to 30 students
(ADR 0003), changes what several lessons can truthfully say. We keep each lesson's point
and change what students do to see it. Prose avoids the node count, which is stated in
`docs/cluster.md`, and output is re-recorded on the real cluster, never hand-edited.

## Decisions

- **Browser steps point at one reference.** `docs/browser-access.md` holds the forward
  commands, with the instance lookup embedded, and what to do when one closes. Each step
  in a session gives only its target and URL, and links there. A closed forward is not
  a Clusterboard failure, so students check it before climbing the diagnostic ladder.
- **Each forward has a fixed local port**, so the instructor can name it and Session 4
  can hold two at once:

  | Target                     | On the VM or node | On the laptop | Open                                      |
  | -------------------------- | ----------------- | ------------- | ----------------------------------------- |
  | Clusterboard under compose | VM `8000`         | `18000`       | `http://localhost:18000`                  |
  | Ingress                    | node `80`         | `18081`       | `http://<your namespace>.localhost:18081` |
  | NodePort                   | node `<the port>` | `18082`       | `http://localhost:18082`                  |

  Forwards default to `10.200.0.10`. A NodePort changes when `web` is recreated, so
  Session 4's rounds restart that forward each round. `web-lb` is checked with `curl`
  from the Student VM.
- **Student setup moves to this repo** as the only copy, because students cannot read
  the instructor's infrastructure repo. Invites therefore go out before setup is due.
  Chrome, Edge, or Firefox is required, because `*.localhost` depends on it.
- **API keeps three replicas, and scales up to five, not six.** Three replicas spread
  across more than one node still show the idea. The spread constraint is a preference,
  so no check requires three different nodes. Each namespace requests 560m at five
  replicas, plus a 50m surge pod during a rollout. Five `c6a.xlarge` (20 vCPUs, with
  `kube-system` requesting about 3.7) fit 29 students, or 26 if every namespace rolls
  out at once; at 30, seven replicas stayed `Pending`, which would look like a planted
  failure. So Workshop 1, with 35 Student VMs, runs on five `c6a.2xlarge`
  (Dbaker1298/still-learning#136): 40 vCPUs, with `kube-system` still requesting
  3,675m (measured 2026-11-08), leaving about 36.3. That fits about 59 namespaces with
  every one mid-rollout, so 35 use about three-fifths, and five replicas stay.
- **Homework 2's cost research prices AWS, and asks what stopping leaves running.**
  `docs/cluster.md` gives the instance type, region, disk, public address, and Lab Hours,
  but no prices. Students read prices on their laptop, since the Student VM's DNS
  blocks the pricing pages. The questions now separate stopping from destroying, ask what
  survives a nightly stop, and ask whether two of today's nodes could join the control
  plane, and at what cost.

## Considered options

- **A second Ingress host under `sslip.io`, a fourth forward for `web-lb`, or an Ingress
  in every planted failure** - each removes a small awkwardness and adds more to break.
  An Ingress in the planted failures is the fallback if rehearsal shows restarting a
  forward takes up a meaningful part of a round.
- **Five replicas throughout** - keeps "every node in the node column", at the cost of
  capacity for the whole workshop.

## To prove in rehearsal

These decisions rest on behaviour nobody has yet seen on the real cluster:

- The dashboard at `<your namespace>.localhost:18081`, with hits climbing, and
  **Ask again** still showing different replicas through a forward.
- `curl -H "Host: <your namespace>.localhost" http://10.200.0.10/` from a Student VM.
- Whether idle and 3-hour limits close a forward, and whether one survives
  `docker compose down` and `up`. How long restarting one takes in a round.
- A throwaway secret typed at git's and `docker login`'s prompts stays out of the
  session log, and whether logs are truncated without `screen`.
- A clone with a deploy key over port 443, and a refused push.

Seen since, and recorded where they are used:

- CPU requested with a full cohort's namespaces at five replicas: rehearsal 3, in
  Decisions above.
- How long a full rebuild takes: `docs/cluster.md` (rehearsal, 2026-11-04).
- A 404 for an unmatched host, and the real output of `curl -vk https://10.200.0.10/`:
  `k8s/session-04/README.md`, re-recorded on the AWS cluster.
