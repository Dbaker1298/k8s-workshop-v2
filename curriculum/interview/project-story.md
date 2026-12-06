# Your project story

"Tell me about a project you worked on" opens most interviews, and this
course prepares you for it. This is a template for your answer: four parts,
about three minutes spoken, in your own words and evidence. It is not a script,
and nothing here is an answer to copy: an answer learnt by heart sounds it.

Copy this file, fill it in, and say it aloud, timed, until it fits in three
minutes without notes (homework 4). Rehearse with the architecture diagrams, then
without: at Session 4's interview debrief you draw two of them, 1 and 3, from
memory on a whiteboard.

## The architecture

Learn it as four small pictures, each answering one interviewer question.
Practise drawing them from memory, talking as you draw: interviewers often hand
you the pen.

### 1. One request, from the browser to Db

What happens when you open the dashboard. The browser loads the page from Web,
then the page's JavaScript asks for served-by, which travels to Db and back:

```mermaid
sequenceDiagram
  autonumber
  participant B as Browser
  participant W as Web pod<br/>nginx
  participant A as API pod<br/>one of three
  participant D as Db pod<br/>Postgres
  B->>W: GET / to any node, on the web NodePort Kubernetes Service
  W-->>B: the dashboard: HTML and JavaScript
  B->>W: GET /api/served-by, the same way
  W->>A: forwarded to http://api:8080, the api ClusterIP Kubernetes Service
  A->>D: record a hit and count them all, via the db ClusterIP Kubernetes Service
  D-->>A: the total, read from the db-data PersistentVolumeClaim
  A-->>W: hits, plus served-by: this pod's name, its node, its version
  W-->>B: the same JSON, shown on the dashboard
```

Be ready to say, for each step:

- **Steps 1 and 3**: a NodePort Kubernetes Service opens one port on every node
  and sends traffic to a ready Web pod, on whichever node it is. Under compose
  this was `ports: "8000:8080"` on your own VM.
- **Step 4**: Web finds API by name. `api` is a ClusterIP Kubernetes Service,
  answered by cluster DNS, and it picks one of API's three ready pods. Under
  compose, `api` was a compose service name, answered by Docker's DNS. (D4)
- **Step 5**: API finds Db the same way, by the name `db`. Its settings come from
  the ConfigMap, its password from the Secret. (D5)
- **Step 7**: which pod answered is the point of Clusterboard. Refresh, and a
  different API pod, on a different node, may answer. (D7)

A Kubernetes Service is not a program the request passes through. It is a stable
name and address that each node's networking rewrites to a ready pod's address.
That is why the diagram shows only pods.

### 2. Worker, which no request reaches

Nothing calls Worker, so no arrow from the browser reaches it. It runs on a timer,
and the dashboard sees only what it leaves in Db:

```mermaid
flowchart LR
  timer(["every 5 seconds"]) --> K["Worker pod<br/>no Kubernetes Service"]
  K -- "count the last minute's hits,<br/>write one heartbeat" --> D[("Db")]
  B(["Browser"]) -- "GET /api/heartbeats" --> W["Web"] --> A["API"]
  A -- "read the newest heartbeats" --> D
```

Be ready to say: what Worker does and why it is a separate component (D3), how you
know it is alive when you cannot call it, and what you would alert on in
production (P12).

### 3. Where the configuration and the data live

No setting is built into an image. Each pod reads its settings from the ConfigMap
`clusterboard`, and the password from the Secret `db`, as environment variables:

| Pod        | From the ConfigMap `clusterboard`                | From the Secret `db` |
| ---------- | ------------------------------------------------ | -------------------- |
| **Web**    | `API_URL`: where API is                          | nothing              |
| **API**    | `PGHOST`, `PGDATABASE`, `PGUSER`: where Db is    | `password`           |
| **Worker** | the same three, and `WORKER_INTERVAL`            | `password`           |
| **Db**     | `PGDATABASE`, `PGUSER`: what to create           | `password`           |

Db's data is the only thing that must outlive a pod:

```mermaid
flowchart LR
  D["Db pod"] -- "mounts" --> V[("db-data<br/>PersistentVolumeClaim")] -- "local-path" --> N["a directory on<br/>one node only"]
```

Be ready to say: what each replaced in `app/compose.yaml` (D5), why the password
is in a Secret and what a Secret does not protect (P4), and what happens to Db
when its node goes away (D6, P1).

### 4. The other way in: Traefik, from Session 4

```mermaid
flowchart LR
  B(["Browser"]) -- "port 80,<br/>your host name" --> T["Traefik<br/>on the node,<br/>shared by every app"]
  T -- "/" --> W["web Kubernetes Service"]
  T -- "/api" --> A["api Kubernetes Service"]
```

Your Ingress holds the rules; Traefik, the ingress controller k3s bundles,
carries them out. Be ready to say why this came after the NodePort, and why your
Ingress needed its own host name (D12).

## 1. The problem (about 30 seconds)

What were you trying to do, and why was it hard? Say it so someone who has never
heard of Clusterboard understands why it mattered.

- What did you start with, and where did it run?
- What was wrong with running it that way? What happens when that one machine goes
  away?
- What did you set out to have at the end?

> _Your answer:_

## 2. What you built (about 60 seconds)

Walk the diagrams. Pick decisions you can defend, and say why, not only what.

- The four components and what each does. Why two Go components? (D3)
- How the images are built and tagged. Why not `latest`? (D1, D2, D11)
- Which Kubernetes object replaced what, from compose to the cluster. (D5)
- How traffic gets from the browser to Db. (D4, D12)
- The one thing on the dashboard that shows what the cluster added over compose
  on one VM. (D7)

> _Your answer:_

## 3. What broke, and how you found out why (about 60 seconds)

The part interviewers remember. Take one real failure you diagnosed, from your
homework 3 diagnostic log or a troubleshooting round, and tell it as symptom,
diagnosis, fix.

- What did you see first, exactly? Which command, and what did it say?
- Which rung of the diagnostic ladder explained it, and what did it show?
- What was the cause, and what was the fix?
- What would you check first if you saw that symptom again?

(D9, D10)

> _Your answer:_

## 4. What you would change for production (about 30 seconds)

This was a dev environment, and the interviewer knows it. Say so before they do,
and show you know what it lacks. Pick the two or three defects from your
production-readiness memo (homework 4) you can argue best.

- Which failure in the course would hurt most in production, and what would you do
  instead? (P1, P8, P15)
- What is missing entirely: security, backups, observability, delivery? (P3, P4,
  P5, P11, P12, P13)
- What a production-grade cluster adds that yours lacks: high availability and
  fault tolerance, and hardening to a standard such as the CIS Benchmark or a
  STIG. (P10, P16, P17)
- One thing you would keep exactly as it is, and why.

> _Your answer:_

## Before you say it aloud

- Every claim is something you did or saw, or you say it is what you would do.
- When you name one, say a compose service or a Kubernetes Service.
- You can answer every question-bank entry tagged above, follow-ups included.
- It fits in three minutes, and you stop there. The interviewer's questions are
  where you show the rest.
