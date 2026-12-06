# Homework 3: from the skeletons, and broken on purpose

After [Session 3](../sessions/session-03.md): one hands-on piece, one of
diagnosis, and one of research. Each names the
[question bank](../interview/question-bank.md) entries it prepares you for: read
them when you finish, and check your answers.

Work in your own namespace, in your clone of this repo. Commit nothing: this is
practice, and one of the files holds a password.

Plan on about four hours. The session filled `api.yaml` only, so this is the
first time you fill the rest. If you have two hours, do part 1 until its
done-when list passes, and one of the two breaks. These hours are an estimate:
take what you need.

## 1. Deploy all of Clusterboard from the skeletons, unaided

**Feeds:** D5, D6, D7, D8, D12.

Session 3 ended with `task clear`, so your namespace is empty. If it isn't, run
`task clear`. Keep a copy of what you filled in during the session, and restore
the skeletons:

```sh
cp -r k8s/session-03 ~/hw3-session-03    # what you filled in, for later
git restore k8s/session-03/
```

Fill in every gap again, and apply the directory, without notes, session
material, the README, your copy, or `k8s/session-03-answers/`, which is
for afterwards. You may use what the cluster tells you: its
error messages, `kubectl explain` (try `kubectl explain
deployment.spec.selector`), and the skeletons' own comments. When stuck, the
running system tells you what is wrong: that is the point.

It is done when:

- `kubectl get pods -o wide` shows every pod `1/1 Running`, and API's three
  replicas, all on your one node. Say why the spread constraint allows that:
  it is a preference.
- The dashboard, on Web's NodePort
  ([A NodePort](../../docs/setup.md#a-nodeport)), shows API's replicas
  answering in turn, a climbing hit count, and Worker's heartbeats.
- `kubectl describe service api` lists three endpoints, and `kubectl describe
  service db` lists one.
- `kubectl delete pod -l app=db` brings Db back with the hit count intact, on
  the node the claim names.
- `kubectl scale deployment db --replicas=0` takes API's replicas to `0/1`, with
  no restarts, and scaling back to 1 makes them ready again.
- `git status` shows `k8s/session-03/secret.yaml` modified, and you have
  committed none of it.

Then compare with what you filled in during the session, and with the answers:

```sh
diff -r ~/hw3-session-03 k8s/session-03
diff -r k8s/session-03-answers k8s/session-03
```

List every difference and decide whether it matters. (The answers have no
`secret.yaml`: the password is yours.) Leave the directory
applied: part 2 breaks it.

## 2. Break it two ways, and diagnose each with the ladder

**Feeds:** D9, D10, P12.

Break your running Clusterboard twice, one change at a time, and diagnose each
with the [diagnostic ladder](../../docs/diagnostic-ladder.md) as if somebody
else had made it.

The rules:

- Each break is one change, to one manifest, applied with `kubectl apply`.
- Neither is one Session 3 walked you through: not the missing password, a
  missing selector, Db scaled to zero, a readiness probe on `/health`, or your
  node cordoned.
- At least one leaves every pod `Running`. Interviewers ask about those most.
- Before applying, write down what you expect: what `kubectl get pods` will
  show, what the dashboard will do, and which rung will explain it.
- Then climb from the first rung, in order, until one explains it. Do not skip
  to the one you expect.
- Fix it by reverting the manifest and applying it, and check Clusterboard
  recovers: served-by, a climbing hit count, and new heartbeats.

Stuck for ideas? Take what one object in these manifests says about another, and
get it slightly wrong: a port, a name, a label, a probe, a key. Or give API's
liveness probe its readiness probe's job, then take Db away.

For each break, write a diagnostic log entry, as the ladder's "Keeping a
diagnostic log" describes, plus two lines:

- **Change**: what you broke, in one line.
- **Prediction**: what you expected, written before you applied it.
- **Symptom**: exactly what `get` showed, and what the dashboard did.
- **Diagnosis**: which rung explained it, and the exact line it showed.
- **Fix**: what you changed back.
- **Surprise**: where the prediction was wrong, and why. If it was right, what
  would have made it wrong?

Then answer:

- Which rung explained each break? Could an earlier rung have, had you read it
  more slowly?
- If this broke in production with nobody watching `kubectl`, how would you have
  found out? What would you alert on?

Keep the log. It supplies your project story's third part, what broke and how
you found out why, and your answer to D9.

When you are done, clear your namespace for Session 4, which starts from empty:
`task clear`. Then `git restore k8s/session-03/`.

## 3. Research: should Db be a StatefulSet?

**Feeds:** P1, P2, D6.

Db is a Deployment of one replica, with `strategy: Recreate` and one
PersistentVolumeClaim. Kubernetes has another workload object meant for things
like databases: the StatefulSet. Using the Kubernetes documentation, write half
a page answering:

- What does a StatefulSet give its pods that a Deployment does not? Cover their
  names, network identity, storage, and start and stop order.
- What is a headless Kubernetes Service, and why does a StatefulSet need one?
- What is `volumeClaimTemplates`, and how does it differ from the one claim
  `db.yaml` names?
- What does a StatefulSet do when a node running one of its pods stops
  answering? Compare it with Db's Deployment.
- With the same local-path StorageClass, would a StatefulSet have kept Db from
  being stranded in Session 3? Why, or why not?
- What would it take to run Postgres with more than one replica in the cluster?
  What does a StatefulSet do for that, and what does it leave to you? Name one
  operator that does the rest.

Then argue it, a paragraph each:

- Should this course's Db be a Deployment or a StatefulSet? Say what the
  change would gain and lose. Read
  [ADR 0001](../../docs/adr/0001-local-path-storage-for-postgres.md)'s
  consequences before you decide.
- Which would you use for a database a business depended on: a Deployment, a
  StatefulSet, an operator, or a database outside the cluster? Say who would
  operate it, because the answer depends on that.

Cite each fact: link the documentation page you read it on.
