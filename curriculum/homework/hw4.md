# Homework 4: ship it, say what is wrong with it, and tell the story

After [Session 4](../sessions/session-04.md), and the last homework: one
hands-on piece, one of writing, and one of rehearsal. Each names the
[question bank](../interview/question-bank.md) entries it prepares you for. Most
are now the production half, P1 to P15, and the memo in part 2 is where you
write your own answers to them.

The cluster stays up until this homework is due. Your instructor will say when
it goes.

Plan on about four hours. If you have two, do the rollout in part 1 and a
half-page memo of three defects. Draw all four project-story pictures here:
the session drew two. These hours are a plan, not a measurement from a cohort.

## 1. Roll out v2.0.0, and roll it back, the way work does

**Feeds:** D11, P13, P15.

In Session 4 you rolled API forward with `kubectl set image` and back with
`kubectl rollout undo`, and neither changed `api.yaml`. This time every change
is made in the file, as it would be in git at work, and you capture what happens
as evidence.

Start from Session 4's directory, filled in with your images at v1.0.0 and
applied to a clear namespace. Clear it first, as between troubleshooting rounds:
the last round's Db, and its password, may still be there. Do not delete every
Secret: `student-token` is your access.

```sh
kubectl delete -f k8s/session-04/
kubectl delete -f k8s/session-03/
kubectl delete events --all
```

Then apply, and make a directory for the evidence:

```sh
kubectl apply -f k8s/session-04/
kubectl rollout status deployment/api
mkdir -p ~/hw4
```

In a second terminal, for the whole of this part, ask API twice a second who
is serving, through the NodePort on a node, and keep every answer. Run this on
your Student VM, where `10.200.0.10` is a node; `localhost` there is the VM,
which has no NodePort:

```sh
port=$(kubectl get service web -o jsonpath='{.spec.ports[0].nodePort}')
while sleep 0.5; do
  echo "$(date +%T) $(curl -s -m 2 -w ' %{http_code}' "http://10.200.0.10:${port}/api/served-by" | tr -d '\n')"
done | tee ~/hw4/requests.txt
```

Each line is the time, API's answer, and the HTTP status. Then, in the first
terminal:

1. **Roll forward, from the file.** In `k8s/session-04/api.yaml`, change the
   image's tag to `api-v2.0.0`, and give the Deployment an annotation, under
   its own top-level `metadata:`, beside `labels:` (not the pod template's,
   which would replace every pod), saying why:

   ```yaml
   annotations:
     kubernetes.io/change-cause: "API v2.0.0, from the file"
   ```

   Then apply it and capture the rollout:

   ```sh
   kubectl diff -f k8s/session-04/api.yaml | tee ~/hw4/1-diff.txt
   kubectl apply -f k8s/session-04/api.yaml
   kubectl rollout status deployment/api | tee ~/hw4/1-rollout.txt
   kubectl rollout history deployment/api | tee ~/hw4/1-history.txt
   kubectl get replicasets -l app=api -o wide | tee ~/hw4/1-replicasets.txt
   ```

2. **Roll back in a hurry.** Pretend v2.0.0 is broken, and undo it the fast
   way:

   ```sh
   kubectl rollout undo deployment/api
   kubectl rollout status deployment/api | tee ~/hw4/2-rollout.txt
   kubectl rollout history deployment/api | tee ~/hw4/2-history.txt
   kubectl diff -f k8s/session-04/api.yaml | tee ~/hw4/2-diff.txt
   ```

   `rollout undo` warns that it will not update the annotation `kubectl apply`
   keeps, and suggests applying your previous file instead. Step 3 does.

3. **Roll back properly.** The cluster says v1.0.0, the file still v2.0.0. Put
   the file back to `api-v1.0.0`, change the annotation to say why, and apply
   it:

   ```sh
   kubectl diff -f k8s/session-04/api.yaml | tee ~/hw4/3-diff.txt
   kubectl apply -f k8s/session-04/api.yaml
   kubectl rollout history deployment/api | tee ~/hw4/3-history.txt
   ```

Stop the loop with Ctrl-C. Count what it saw:

```sh
grep -c '"version":"v1.0.0"' ~/hw4/requests.txt
grep -c '"version":"v2.0.0"' ~/hw4/requests.txt
grep -vc ' 200$' ~/hw4/requests.txt
```

Then answer, pointing at the lines of evidence:

- How long did step 1's rollout and step 2's rollback each take, from the first
  answer at the new version to the last answer at the old one?
- How many requests failed, and when? Why did they fail, and what would it take
  for none to? (P15)
- What did `kubectl diff` show after step 2, and what would the next
  `kubectl apply` of the directory have done if you had skipped step 3?
- In the three histories, which revision numbers appeared, disappeared, or
  were reused, and why?
- Step 2 fixed the cluster at once; step 3 replaced no pods, only made the file
  agree with the cluster. Why would a team still insist on rolling back by
  changing the file, and what would they want instead of you running
  `kubectl apply` by hand? (P13)
- Stretch: do the same for Web and Worker, and say where on the dashboard each
  version shows.

Keep `~/hw4`. When an interviewer asks D11, this is what you did, and the counts
are what you saw.

## 2. Write your production-readiness memo

**Feeds:** P1 to P15, and the fourth part of your project story.

This workshop built a dev environment, and every interviewer who hears about it
asks next: would you run it like that in production? Here you write the
production half of your answers yourself, from what you saw. Only an answer
from your own evidence is one you can defend. Recited from someone else's
list, it is not.

Write one page, no more, before your instructor sends the production model
answers. The questions, weak answers, and follow-ups are already in the bank.
The model answers are not, so the memo cannot be a paraphrase of them. Name
five defects in this dev environment, and for each:

- **The defect**, in one sentence.
- **The evidence**: what you saw in the workshop that shows it, with the command
  and the line of output, or what would happen, and how you know.
- **What it costs in production**: who is hurt, and how badly, when it goes
  wrong.
- **The fix**: what you would do instead, and what that fix costs in turn.

The rules:

- At least two come from something you watched go wrong in this workshop, on
  purpose or not.
- At least one is not about a Kubernetes object: think of the images, how a
  change reaches the cluster, how anyone would learn something was wrong, or the
  cluster itself.
- Start from your list, kept through Sessions 3 and 4, of what you would not run
  in production, and from the defects you argued at the interview debrief.

Then, once the production model answers arrive, compare. Below the memo, not
in it, list each defect you wrote with the question-bank tag it answers; then
each bank entry your memo lacks, and whether you now think it belongs in your
five. Keep the memo as written. Where an answer disagrees with you, decide
which of you is right, and why.

## 3. Rehearse your project story aloud

**Feeds:** D1 to D13, and every entry your project story tags.

Copy [your project story](../interview/project-story.md) somewhere of your own,
and fill in its four parts in your own words. The third comes from your homework
3 diagnostic log, or a troubleshooting round; the fourth from your memo.

Then say it aloud, timed, until it fits:

1. Say it with the template in front of you, timed, and record it.
2. Listen back. Cut whatever you would not want to be asked about, and whatever
   took longer to say than it was worth.
3. Say it again without notes. Repeat until it fits in three minutes, without
   notes, three times in a row.
4. Draw the four architecture pictures from memory, on paper, while you say the
   second part. Interviewers often hand you the pen.
5. Have someone play the interviewer: after the three minutes, they ask the
   follow-up to any question-bank entry your story tags. Answer it.

It is done when:

- It fits in three minutes, without notes, and you stop there.
- Every claim is something you did or saw, or say you would do.
- When you named one, you said a compose service or a Kubernetes Service.
- You can answer the follow-up to every entry it tags.

Note which follow-ups you could not answer, and reread those entries. They find
the edge of what you know, which is exactly what the interviewer looks for.
