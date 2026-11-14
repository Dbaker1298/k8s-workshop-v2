# Session 1: Clusterboard in containers, on one VM

You take Clusterboard from source to all four components under docker-compose
on your Student VM: Db's data surviving a restart, components finding each other
by name, three API containers taking turns. Then you see what happens if the
Student VM goes away.

These are goals, not a timetable. Do them in the order below. If you fall
behind, jump to the heading the instructor names. By the end, each should be
true of you.

## Before you start

- A terminal on your Student VM ([setup guide](../../docs/student-setup.md),
  steps 4 and 5), and a clone of this repo (step 6). Docker with the compose
  plugin, Task, and `git` are already there: `docker compose version` answers.
- Your clone up to date: `git pull --ff-only` in `~/k8s-workshop-v2`. The
  instructor may have corrected something since you cloned.
- Commands run from the repo root, except `docker compose`, which runs from
  `app/`, where `compose.yaml` is. From the root, add `-f app/compose.yaml`.

## Goals

### Read Clusterboard before you containerize it

- Name the four components, Web, API, Worker, and Db, say what each does, and
  find each one's source under `app/`.
- Say what **served-by** is, and where API gets its three fields
  (`app/api/main.go`): replica name from `REPLICA_NAME`, else the hostname;
  node from `NODE_NAME`, here your Student VM; version, stamped into the binary
  at build time.
- Find how Web reaches API: nginx serves the dashboard and forwards everything
  under `/api/` to `API_URL` (`app/web/nginx/default.conf.template`).

### Know what Worker is for

Web answers your browser, API answers Web, Db stores data. Worker is the odd
one out: nobody ever sends it a request.

```mermaid
flowchart LR
  Browser -->|"HTTP, port 8000"| Web
  Web -->|"/api/ requests"| API
  API -->|"record hits, read heartbeats"| Db
  Worker -->|"every 5 s: count hits, write a heartbeat"| Db
```

Every arrow is a request, from the side that starts it. No arrow points at
Worker.

- Say what Worker does. Every 5 seconds, one **tick**:
  - It asks Db how many hits came in the last minute, and from how many API
    containers.
  - It writes that to Db as one **heartbeat**: the two counts, plus Worker's
    replica name, node, and version.
  - It logs one line. See `tick()` in `app/worker/tick.go`.
- Say how the dashboard shows it. Web cannot ask Worker anything: it asks API
  for `/api/heartbeats`, and API reads what Worker wrote to Db. You see what
  Worker wrote, never Worker itself.
- Say why it exists: most real systems have work no request starts, such as
  sending queued email, nightly reports, or deleting old data.
- Say why it is separate from API: with three API containers the counting still
  happens once, and Worker crashing does not stop API answering.
- Say why it has no port: it listens on nothing, so you cannot `curl` it. Only
  its logs and heartbeats show it. When it breaks, you find out why with the
  [diagnostic ladder](../../docs/diagnostic-ladder.md), a fixed order of checks
  you use later today. That is why the workshop breaks Worker on purpose.

### Read a multi-stage Dockerfile, line by line

- Walk `app/api/Dockerfile` top to bottom and say what each line is for.
- Say what the build stage leaves behind, and what the final stage keeps: one
  binary, on `scratch`, with no shell and no package manager.
- Explain why `scratch` works: with `CGO_ENABLED=0` the binary is static and
  needs nothing from the system.
- Explain why `go.mod` and `go.sum` are copied, and dependencies downloaded,
  before any source. Session 2 measures the gain.
- Find where the version comes from: a build argument, written in by
  `-ldflags`, so one source builds v1.0.0 and v2.0.0.
- Compare Web's Dockerfile: the same two stages, Node.js to build, nginx to
  serve.

### Build, run, and look inside one container

- Build API's image yourself:

  ```sh
  docker build --build-arg VERSION=v1.0.0 -t clusterboard:api-v1.0.0 app/api
  ```

- Run it alone, publishing its port, and ask who is serving:

  ```sh
  docker run -d --name api-alone -e NODE_NAME="$(hostname)" -p 8080:8080 clusterboard:api-v1.0.0
  curl -si localhost:8080/api/served-by
  ```

  It answers `503 Service Unavailable`, with
  `{"error":"Db unavailable","served_by":{...}}`. Both halves are right: with no
  Db it cannot count the hit, and it still says who served you.
- Read `docker logs api-alone`: with no `PGHOST` it tries Db at `localhost`,
  which inside a container is the container itself.
- Try `docker exec -it api-alone sh`, and explain why it fails with
  `exec: "sh": executable file not found in $PATH`: a `scratch` image holds only
  the binary.
- Use `docker inspect api-alone` to find its state, its user (`65532:65532`,
  not root), its environment, and its published ports.
- Explain `-p 8080:8080`: a Student VM port forwarded into the container.
  Remove it with `docker rm -f api-alone`, rerun without `-p`, and show `curl`
  can no longer reach it.
- Start it without `NODE_NAME`, with `docker run --rm clusterboard:api-v1.0.0`,
  and read why it exits at once:
  `NODE_NAME is not set: it must name the Student VM or the node`.
- Clean up with `docker rm -f api-alone`.

### Run the whole stack with compose

- Bring Clusterboard up with `task up`. It writes `app/.env` (your Student VM's
  hostname and a random Db password, never committed), then runs
  `docker compose up -d --build`.
- [Forward](../../docs/browser-access.md) Clusterboard under compose, open
  `http://localhost:18000`, and read served-by, the hit count, and Worker's heartbeats.
- Read `app/compose.yaml` beside what is running, and account for every compose
  service: image, build, `environment:`, `restart:` policy, and network.
- Explain why only Web publishes a port (`8000:8080`), and why API publishing
  none lets it scale.
- Watch Worker. `docker compose logs -f worker` prints one line a tick:
  `heartbeat 12 written: 1 hits in the last minute, across 1 API replicas`.
  Refresh the dashboard and the counts go up.
  `curl -s localhost:8000/api/heartbeats` shows the same heartbeats, through Web and API.
- Use `docker compose ps`, `docker compose logs -f worker`, and
  `docker compose exec web sh`, and say which answers which question.

### Prove the named volume keeps Db's data

- Note the hit count. Run `docker compose down`, then `docker compose up -d`:
  the count carries on.
- Find the named volume, `clusterboard_db-data`, with `docker volume ls`, and
  its location on your Student VM with `docker volume inspect`.
- Run `docker compose down --volumes` (what `task down` does), then
  `docker compose up -d`: the count starts again.
- Explain the difference: the container is disposable; the named volume is not,
  until you ask for it to go.

### Find a container by name on a bridge network

- Find the network compose made, `clusterboard_clusterboard`, a bridge, with
  `docker network ls`.
- From inside Web, look API up by its compose service name, and query it:

  ```sh
  docker compose exec web nslookup api.
  docker compose exec web wget -qO- http://api:8080/api/served-by
  ```

  The trailing dot in `api.` means "exactly this name": without it, `nslookup`
  may try your Student VM's search domains first and report those failures.
- Explain who answered: Docker's DNS server, at `127.0.0.11` in every container
  on the network, which knows each compose service's name.
- Show that `curl http://api:8080` from the Student VM itself fails: the name
  exists only on the compose network.

### Scale API, and watch served-by rotate

- Run three API containers:

  ```sh
  docker compose up -d --scale api=3
  docker compose ps api
  ```

- Show that `nslookup api.` from Web now returns three addresses.
- Refresh the dashboard, or `curl localhost:8000/api/served-by` a few times, and watch the
  replica name rotate between three container IDs. These are containers of one
  compose service, not replicas: that word is Kubernetes'.
- Note what does not change: the node field names your Student VM every time.
  Three containers, one Student VM.
- Try `docker compose up -d --scale web=2`, and explain the failure,
  `Bind for 0.0.0.0:8000 failed: port is already allocated`: one port on one
  Student VM can be published by only one container.
- Scale back with `docker compose up -d --scale api=1 --scale web=1`.

### Break Worker, and climb the ladder under compose

This is the **crash-loop** planted failure: a component pointed at the wrong
Db, dying and restarting over and over. You cause it yourself.

- In `app/compose.yaml`, change Worker's `PGHOST` from `db` to `postgres`, then
  run `docker compose up -d`. Compose recreates Worker with the new setting.
- Symptom: the dashboard loads and API answers, but no new heartbeats.
- Climb the [diagnostic ladder](../../docs/diagnostic-ladder.md), compose
  column:
  - **get**: `docker compose ps -a worker` shows Worker `Restarting (1)`, or
    briefly `Up`. It keeps being restarted.
  - **describe**: `docker inspect clusterboard-worker-1 --format '{{.RestartCount}}'`
    climbs each time you ask.
  - **logs**: `docker compose logs worker` keeps every run, and each says what
    it tried and why it gave up:

    ```
    Worker v1.0.0 starting as replica ... on ...: Db is postgres:5432, database clusterboard, user clusterboard; a heartbeat every 5s
    create heartbeats table: failed to connect to `user=clusterboard database=clusterboard`:
    	hostname resolving error: lookup postgres on 127.0.0.11:53: no such host
    ```

    Docker's DNS has no `postgres`. If the lookup hangs instead, the second
    line is `no answer from Db at postgres:5432 within 10s`.

- Resolved on the **logs** rung. The first line is the fastest route: Worker
  names the Db it wants before failing to find it.
- Fix it: `git restore compose.yaml` (from `app/`), `docker compose up -d`, and watch the
  heartbeats resume.
- Explain who restarted Worker: Docker on your Student VM, following its
  `restart: unless-stopped` policy.
- Write it up in three lines, symptom, diagnosis, and fix, as the ladder's
  "Keeping a diagnostic log" describes: the first entry in your diagnostic log.

### Watch a memory limit kill a container

- Run a throwaway container from Web's image, allowed 32MiB, and make it ask
  for more:

  ```sh
  docker run --name oom-demo --memory 32m clusterboard:web-v1.0.0 sh -c 'head -c 100m /dev/zero | tail'
  ```

  It prints `Killed` and stops. `/dev/zero` has no line breaks, so `tail` holds
  everything it reads in memory until the kernel kills it at the limit.
- Find out what killed it, as if you had not been watching:

  ```sh
  docker ps -a --filter name=oom-demo
  docker inspect oom-demo --format '{{.State.OOMKilled}} {{.State.ExitCode}}'
  ```

  `Exited (137)`, and `true 137`. 137 is 128 plus 9, the signal the kernel's
  out-of-memory killer sends. `docker logs oom-demo` says only `Killed`, not by
  what or why. `docker inspect` does.
- Remove it with `docker rm oom-demo`. You meet this again in Session 4, on the
  cluster, where the container killed is Web itself.

### End on the problem Session 2 starts from

- Say where every part of Clusterboard is: every container, the named volume,
  the network, and the only published port are on one Student VM.
- Explain the limit of `restart: unless-stopped`: it restarts a container on
  this Student VM. Nothing restarts the Student VM, and nothing else can run
  Clusterboard, because nothing else knows it exists.
- Watch the instructor stop Docker on their own Student VM, and everything go:
  Web, every API container, Worker, and Db. You have no root on yours to do the
  same, and a Student VM you powered off would not come back until Lab Hours
  next start. It all returns only with the Student VM, and Db's data is only as
  safe as that one disk.
- Say in a sentence what you want instead: several machines, and something
  watching them that puts Clusterboard back on whichever is still up. That is
  the cluster, from Session 2.

## Planted failures in this session

| Planted failure | How you meet it                           | Symptom                                                     | Rung that resolves it  |
| --------------- | ----------------------------------------- | ----------------------------------------------------------- | ---------------------- |
| crash-loop      | Worker's `PGHOST` changed to `postgres`   | Worker `Restarting`, over and over; no new heartbeats       | logs                   |
| oom-kill        | A container given 32MiB, asked for 100MiB | `Killed`, then `Exited (137)`; logs say nothing more        | describe (`OOMKilled`) |

The crash-loop returns in Session 2, as API without `NODE_NAME`, and the
oom-kill in Session 4, as Web on the cluster. Both return in Session 4's
troubleshooting rounds, where nobody tells you which failure it is.

## Homework

[Homework 1](../homework/hw1.md): rebuild the compose file and Worker's
Dockerfile with Docker's documentation, measure what multi-stage builds save,
and research the three kinds of Docker mount. Do it any time.

## Words to get right

From [GLOSSARY.md](../../GLOSSARY.md): **image**, **container**, **tag**,
**compose service**, **named volume**, **Student VM**, **served-by**, **hit**,
**heartbeat**, **tick**. There is no bare "service": `api` in `app/compose.yaml`
is a compose service. The machine running docker-compose is your Student VM,
never a node: nodes arrive in Session 2.

## Supplement

Optional, on a Linux machine of your own with `sudo`, which the Student VM does
not give: [a container is a process](../supplemental/index.html), Clusterboard's
API read from the kernel's side, through its Linux namespaces and cgroup. It
comes in a WSL track and an Ubuntu track. Start with the
[supplement setup guide](../../docs/supplement-setup.md): it sets up your own
VM, and opens the supplements in your browser with `task supplement:open`.
