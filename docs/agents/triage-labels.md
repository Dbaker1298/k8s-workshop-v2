# Triage Labels

The skills speak in terms of five canonical triage roles. This file maps those roles to the actual label strings used in this repo's issue tracker.

| Canonical role    | Label in our tracker | Meaning                                  |
| ----------------- | -------------------- | ---------------------------------------- |
| `needs-triage`    | `needs-triage`       | Maintainer needs to evaluate this issue  |
| `needs-info`      | `needs-info`         | Waiting on reporter for more information |
| `ready-for-agent` | `ready-for-agent`    | Fully specified, ready for an AFK agent  |
| `ready-for-human` | `ready-for-human`    | Requires human implementation            |
| `wontfix`         | `wontfix`            | Will not be actioned                     |

When a skill mentions a role (e.g. "apply the AFK-ready triage label"), use the corresponding label string from this table.

Edit the right-hand column to match whatever vocabulary you actually use.

## Other labels

These sit alongside the triage roles and don't replace them. An issue carries one triage role, plus any of these that apply.

| Label                | Use it for                                                                                                 |
| -------------------- | ---------------------------------------------------------------------------------------------------------- |
| `aws-migration`      | AWS edition work tracked by Dbaker1298/still-learning#70                                                   |
| `workshop-1-blocker` | Must be done before Workshop 1 on 2026-11-09                                                               |
| `instructor-sync`    | Moves a line, heading, command or output the instructor repo cites: needs `task sync` and a citation check |
| `area:curriculum`    | `curriculum/`: sessions, homework, question bank                                                           |
| `area:manifests`     | `k8s/`: skeletons and their READMEs                                                                        |
| `area:app`           | `app/`: Clusterboard's code and images                                                                     |
| `area:docs`          | `docs/`, `README.md`, `GLOSSARY.md` and ADRs                                                                |
