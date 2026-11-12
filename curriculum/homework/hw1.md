# Homework 1: rebuild it yourself

After [Session 1](../sessions/session-01.md): three hands-on pieces and one of
research. Each names the [question bank](../interview/question-bank.md) entries
it prepares you for: read them when you finish, and check your answers.

Work on your Student VM, in your clone of this repo. Parts 1 and 2 delete a
file the repo needs; `git restore` brings it back. Commit nothing: this is
practice.

Do it any time: it is reviewed in a separate session. Plan on two to three
hours. `task seam1`, the smoke test, is the check for parts 1 and 2; its
failures say what it expected.

Use anything except the file you deleted: Docker's documentation (the
[Compose file reference](https://docs.docker.com/reference/compose-file/) and
the [Dockerfile reference](https://docs.docker.com/reference/dockerfile/)),
any internet resource, and the Session 1 document.

## 1. Rebuild the compose stack

**Feeds:** D4, D5, D6.

Delete Clusterboard's compose file and everything it made:

```sh
task down
docker image rm $(docker image ls -q clusterboard) 2>/dev/null
rm app/compose.yaml
```

Then write a new `app/compose.yaml`. What each compose service needs:

| Compose service | Built from, or image                                       | Settings                                                                                                                                           |
| --------------- | ---------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| `web`           | built from `app/web`, with the build argument `VERSION`    | `API_URL: http://api:8080`. Publishes `${WEB_PORT:-8000}` on the Student VM to port 8080 in the container                                          |
| `api`           | built from `app/api`, with the build argument `VERSION`    | `NODE_NAME`, from `app/.env`. `PGHOST: db`, `PGDATABASE: clusterboard`, `PGUSER: clusterboard`, and `PGPASSWORD`, from `app/.env`                  |
| `worker`        | built from `app/worker`, with the build argument `VERSION` | The same as `api`, plus `WORKER_INTERVAL: ${WORKER_INTERVAL:-5s}`                                                                                  |
| `db`            | the image `postgres:17-alpine`                             | `POSTGRES_DB: clusterboard`, `POSTGRES_USER: clusterboard`, and `POSTGRES_PASSWORD`, from `app/.env`. Keeps its data in `/var/lib/postgresql/data` |

`task up` writes `app/.env` with `NODE_NAME` and `POSTGRES_PASSWORD`; write
`${POSTGRES_PASSWORD}` in the file, never the password itself. Pass `v1.0.0` as
each `VERSION`. API and Worker give up if Db isn't ready yet: look up
`restart` and `depends_on`.

It is done when:

- `task seam1` passes.
- `task up` starts all four, and the dashboard at `http://localhost:18000`,
  [through a forward](../../docs/browser-access.md), shows served-by, a
  climbing hit count, and Worker's heartbeats.
- Stretch: Db's data is on a named volume (`docker compose down` then `up -d`
  keeps the hit count), and `docker compose up -d --scale api=3` works.

Then compare with the original, and restore it:

```sh
git diff app/compose.yaml
git restore app/compose.yaml
```

Which differences matter? Those are what to look up.

## 2. Write Worker's Dockerfile

**Feeds:** D1, D2.

```sh
rm app/worker/Dockerfile
```

Write a new `app/worker/Dockerfile`. Worker is Go: `app/worker` holds its
`go.mod`, `go.sum`, and `.go` files, and `go build` turns them into one binary.
API's Dockerfile, `app/api/Dockerfile`, is a working example of the same shape.

It is done when:

- It has two stages: a build stage from a Go image that runs `go build`, and a
  final stage `FROM scratch` holding only the binary.
- A `VERSION` build argument sets the version: `docker compose logs worker`
  says `Worker v1.0.0 starting`. Look for `-ldflags` and `main.version` in API's
  Dockerfile.
- `task seam1` passes.
- Stretch: dependencies download before the source is copied in, it runs as a
  non-root user, and `task lint:infra` passes (hadolint checks every
  Dockerfile).

Then compare and restore, and run `task up` so the stack is built from the
repo's own files again:

```sh
git diff app/worker/Dockerfile
git restore app/worker/Dockerfile
task up
```

## 3. Measure what a multi-stage build saves

**Feeds:** D2, P5.

Build each component twice: as it is, and stopped after its build stage with
`--target build`, which is the image a single-stage Dockerfile would ship. The
`hw1-` tags keep them apart from Clusterboard's own:

```sh
for c in api worker web; do
  docker build --build-arg VERSION=v1.0.0 -t "hw1-$c:multi-stage" "app/$c"
  docker build --build-arg VERSION=v1.0.0 --target build -t "hw1-$c:single-stage" "app/$c"
done
docker image ls --filter 'reference=hw1-*'
```

Record a table: component, single-stage size, multi-stage size. Then answer:

- Why do the Go images shrink so much more than Web?
- Apart from disk space, what does the smaller image buy you?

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
- All three live on one Student VM. What happens to Db's data if its disk fails?
  Keep your answer: you meet the question again in Session 3.
