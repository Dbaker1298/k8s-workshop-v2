# Homework 1: from a blank file

After [Session 1](../sessions/session-01.md): three hands-on pieces and one of
research. Each names the [question bank](../interview/question-bank.md) entries
it prepares you for: read them when you finish, and check your answers.

Work on your Student VM, in your clone of this repo. The first two pieces delete
a file the repo needs; `git restore` brings it back. Commit nothing: this is
practice.

Plan on about four hours. If you have two, do parts 1 and 2 only, and stop
when `task seam1` passes. Parts 3 and 4 can follow. These hours are a plan,
not a measurement from a cohort.

Parts 1 and 2 are required before Session 2. `task seam1` is the check, and it
must pass. Part 3 is required before Session 2 compares image sizes; if it is
not done by then, use the sizes in that section and finish part 3 after. Part 4
can wait.

## 1. Rebuild the compose stack from scratch, without notes

**Feeds:** D4, D5, D6.

Delete Clusterboard's compose file and everything it made, then write a new one
from a blank file, without notes, session material, or the old file. When stuck,
the running system tells you what is wrong: that is the point.

```sh
task down                                   # stop the stack, delete its named volume
docker image rm $(docker image ls -q clusterboard) 2>/dev/null
rm app/compose.yaml
```

Write `app/compose.yaml`. It is done when:

- `task up` builds all three images from source and starts all four components,
  and the dashboard at `http://localhost:18000`, [through a forward](../../docs/browser-access.md),
  shows served-by, a climbing hit count, and Worker's heartbeats.
- Only Web publishes a port.
- Db's data is on a named volume: `docker compose down` then `up -d` keeps the
  hit count, and `down --volumes` loses it.
- Components find each other by compose service name, never by address. The
  names are `web`, `api`, `worker`, and `db`: Web's `API_URL` and the smoke test
  both expect them.
- `docker compose up -d --scale api=3` works, and served-by rotates between three
  containers.
- The password comes from `app/.env`, never from the file itself.
- `task seam1`, the smoke test, passes against your file. It sets its own
  environment, as `task up` does through `app/.env`: `NODE_NAME`,
  `POSTGRES_PASSWORD`, `WEB_PORT` (the port Web is published on), and
  `WORKER_INTERVAL` (how often Worker ticks). Its failures say what it expected.

Then compare, and restore the original:

```sh
git diff app/compose.yaml
git restore app/compose.yaml
```

List every difference and decide whether it matters. The ones that do are what
you did not yet understand.

## 2. Write Worker's Dockerfile from a blank file

**Feeds:** D1, D2.

```sh
rm app/worker/Dockerfile
```

Write `app/worker/Dockerfile`. It is done when:

- It has two stages: a build stage with the Go toolchain, and a final stage
  `FROM scratch` holding only the binary.
- Dependencies download before the source is copied in, so editing a `.go` file
  does not download them again.
- A `VERSION` build argument stamps the version in at build time:
  `docker compose logs worker` says `Worker v1.0.0 starting`.
- It runs as a non-root user.
- It exposes no port: Worker listens on nothing.
- The image is about the size of API's (`docker image ls clusterboard`).
- `task seam1` passes with it, checking that Worker runs, writes heartbeats,
  reports its version, and publishes no port.
- Stretch: `task lint:infra` passes (it runs hadolint over every Dockerfile in
  the repo).

`app/worker/main.go` and `app/worker/go.mod` show what the build needs, and
`app/worker/.dockerignore` what it is given. Then compare with
`git diff app/worker/Dockerfile`, restore with
`git restore app/worker/Dockerfile`, and run `task up`, so Session 2 starts from
images built from the repo's own files.

## 3. Measure what a multi-stage build saves

**Feeds:** D2, P5.

Build each of API, Worker, and Web twice: as it is, and single-stage (copy the
Dockerfile outside the repo and delete its final stage, so the image that ships
is the one the build ran in). Use tags that do not overwrite Clusterboard's own:

```sh
docker build --build-arg VERSION=v1.0.0 -t hw1-api:multi-stage app/api
docker build --build-arg VERSION=v1.0.0 -t hw1-api:single-stage -f ~/hw1/api.Dockerfile app/api
docker image ls --filter 'reference=hw1-*'
```

Record a table: component, single-stage size, multi-stage size, and what the
multi-stage build's final stage is based on. Then answer:

- Why do the Go images shrink so much more than Web?
- What is in the single-stage images that the running program never uses?
- Docker Hub shows smaller sizes than `DISK USAGE` in `docker image ls`. Why?
- Apart from disk space, what does the smaller image buy you?

The single-stage Web image need not serve the dashboard properly. It exists to
be measured.

## 4. Research: bind mount, named volume, and tmpfs

**Feeds:** D6, P3.

Using Docker's documentation, write half a page answering, for each of the
three kinds of mount (a bind mount, a named volume, and a tmpfs mount):

- Where does the data live, and who manages that place?
- How long does it last: the container's life, the Student VM's, or until
  someone deletes it?
- What is it for? Give one real-work use.

Then:

- Why does Db use a named volume in `app/compose.yaml`, and what would change if
  it used a bind mount to a directory on your Student VM?
- Which would you use to share your source code with a container while you edit
  it, and which to hold a secret that must never touch the disk?
- All three live on one Student VM. What happens to Db's data if its disk fails?
  Keep your answer: it is the first half of a production question you meet again
  in Session 3.
