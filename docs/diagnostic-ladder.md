# The diagnostic ladder

When something on the cluster breaks, climb the same six rungs in the same
order, every time. Stop when a rung tells you why. Skip none because you think
you know the answer.

If it is the browser that cannot reach a page, first check you are using the
right address for your own VM, as
[Open a page in your browser](setup.md#open-a-page-in-your-browser) says: under
WSL a NodePort needs Ubuntu's address, not `localhost`, and through an SSH tunnel
a closed connection closes every page. A wrong address is not a Clusterboard
failure, and no rung will find it.

1. **get**: what state is everything in?
2. **describe**: what does Kubernetes know about it that `get` does not show?
3. **logs**: what is the container saying?
4. **logs --previous**: what did the container say before it last died?
5. **events**: what has happened in the namespace lately?
6. **exec**: what does it look like from inside the container?

A method beats intuition you do not have yet. It is also what an interviewer
wants when they ask "a pod won't start, what do you do?": the rungs, in order,
and what each would tell you.

Your local kubectl, not the cluster, decides what `get` and `describe` print,
and it changes between versions. Use a kubectl within one minor version of the
cluster's (`kubectl version` shows both), or your output will not match this
page.

## The rungs

### 1. get

```sh
kubectl get pods
kubectl get pods -o wide              # and which node each pod is on
kubectl get deployments,services,endpointslices,pvc
```

`get` shows state, not reasons. Read three columns of `kubectl get pods`:

- **READY**, as `1/1`: how many containers in the pod are ready, of how many.
  A pod can be `Running` and `0/1`.
- **STATUS**: the phase, or the reason a container is not running.
- **RESTARTS**: a number that keeps climbing means a container keeps dying.

What STATUS means, and where to go next:

| STATUS                       | What it means                                                   | Next rung                                 |
| ---------------------------- | --------------------------------------------------------------- | ----------------------------------------- |
| `Pending`                    | The pod has no node yet: the scheduler cannot place it          | describe (its Events)                     |
| `ContainerCreating`          | It has a node, which is setting it up. Brief, normally          | describe, if it stays                     |
| `ErrImagePull`               | The node could not pull the image                               | describe                                  |
| `ImagePullBackOff`           | The same, and the node is waiting longer between tries          | describe                                  |
| `CreateContainerConfigError` | The pod's configuration cannot be built into a container        | describe                                  |
| `Error`                      | The container exited with a failure                             | logs                                      |
| `CrashLoopBackOff`           | It keeps exiting, and the kubelet waits longer between restarts | logs --previous                           |
| `OOMKilled`                  | The kernel killed it for using more memory than its limit       | describe (its Last State)                 |
| `Running`, `0/1`             | Running, but its readiness probe is failing                     | describe (its Events)                     |
| `Running`, `1/1`             | Kubernetes thinks it is fine                                    | Is it? See "Running, and nothing answers" |

`ErrImagePull` and `ImagePullBackOff` alternate, as do `Error` and
`CrashLoopBackOff`: the second of each is the kubelet waiting to try again. A
container that dies after a few seconds also shows `Running`, even `1/1`,
between deaths. A climbing RESTARTS count is the tell.

### 2. describe

```sh
kubectl describe pod <pod>           # one pod, by its name from get
kubectl describe deployment <name>
kubectl describe service <name>
```

Describe one pod, by name. `kubectl describe pod -l app=<component>` describes
every matching pod, and when there is more than one it leaves out their Events,
the part you most need.

Read a pod's description from the bottom. **Events**, the last section, is where
the scheduler and the kubelet say what went wrong: why a pod cannot be placed,
an image cannot be pulled, or a probe failed, or which key a ConfigMap or Secret
lacks. Higher up are each container's **State** and **Last State**, with the
reason and exit code of its last death, and its **Limits**, **Requests**,
**Liveness**, **Readiness**, and **Environment**.

A Kubernetes Service's description shows its **Selector** and its
**Endpoints**: the addresses of the ready pods it sends traffic to.

### 3. logs

```sh
kubectl logs deployment/<name>       # one of its pods
kubectl logs <pod>
kubectl logs -l app=<component>      # all its pods
```

What the container wrote to its output. Clusterboard's components start by
saying who they are and where they think Db is, so read the first lines. A pod
that never started a container has no logs: `logs` says so, which tells you to
go back to describe.

### 4. logs --previous

```sh
kubectl logs deployment/<name> --previous
```

The log of the run before the current one. Whether `logs` or `logs --previous`
shows the run that died depends on the moment, so check STATUS first:

- **`Error`**: the dead run is still the pod's current container, awaiting
  restart. Plain `logs` shows it, and why it died. `--previous` asks for the run
  before that, which the kubelet has already discarded, and says
  `unable to retrieve container logs`.
- **`Running`, or `CrashLoopBackOff`**: a new run has started, or is about to.
  Plain `logs` shows the new run, which may not have said anything yet. The run
  that died is `--previous`.

So when a container keeps dying, ask both: between them they always hold the
last run that died.

### 5. events

```sh
kubectl events                       # the namespace's events, oldest first
kubectl events --for pod/<pod>
kubectl events --types=Warning
```

The events `describe` shows, for the whole namespace at once, in order. Use it
when you do not know which object is at fault, or to see what happened first.

Events last about an hour and outlive their pods. After you delete and reapply
something, the old pods' events are still listed, under names that no longer
exist. Read the OBJECT column, or start clean with `kubectl delete events --all`.

### 6. exec

```sh
kubectl exec deploy/<name> -- <command>
kubectl exec -it deploy/<name> -- sh
```

Run a command inside a running container: read its environment with `env`, its
files, its memory limit in `/sys/fs/cgroup/memory.max`, or query another
component from where this one stands. It comes last because it needs a running
container, and most failures are explained before here. API's and Worker's
images hold only their program, not even a shell, so there is nothing to exec
into. Web's and Db's have a shell, and Web's has `wget`, so from Web you can ask
API what Web would get:
`kubectl exec deploy/web -- wget -qO- http://api:8080/api/served-by`.

## Running, and nothing answers

The hardest failure for the ladder, and the one interviewers ask about most:
every pod is `Running`, and the dashboard still fails. A Kubernetes Service
sends traffic only to pods that match its selector **and** are ready, so it can
have nothing to send to in two ways. Describe tells them apart:

```sh
kubectl describe service <name>      # its Selector, and its Endpoints: the ready ones
```

If `Endpoints` is empty, ask which half failed.

**Are the pods ready?** `kubectl get pods` shows READY. `0/1` means the pods
exist and match, but fail their readiness probe, so the Kubernetes Service
leaves them out. `kubectl describe pod <pod>` shows the probe, and the Events say
what it got back: a status code, a refused connection, or a timeout. Nothing
restarts: readiness only takes a pod out of its Kubernetes Service, and the pods
stay `Running` as long as you leave them.

The Kubernetes Service still knows those pods. Its EndpointSlices list every
matching pod, ready or not, so `kubectl get endpointslices` shows addresses and
traffic seems to have somewhere to go. Describe them to see which are ready:

```sh
kubectl describe endpointslices -l kubernetes.io/service-name=<name>   # Ready: false
```

**Do the pods match?** If the pods are `1/1` and the Kubernetes Service still
has no endpoints, it is not selecting them. Nothing checks that its selector
matches any pod: it is created, and quietly sends traffic nowhere. Compare the
two:

```sh
kubectl get service <name> -o jsonpath='{.spec.selector}'
kubectl get pods --show-labels
kubectl get pods -l <key>=<value>    # the selector, exactly: does it find any?
```

Every label in the selector must be on the pod, with the same value and
spelling. The pod may carry more labels than the selector names, never fewer.

## The ladder under compose

Session 1 has no cluster, but the method is the same, with other commands:

| Rung                  | Under compose                                                                                   |
| --------------------- | ----------------------------------------------------------------------------------------------- |
| get                   | `docker compose ps -a`, where a container that keeps restarting shows `Restarting`, or `Up` for a moment |
| describe              | `docker inspect <container>`: its state, exit code, and `RestartCount`                          |
| logs, logs --previous | `docker compose logs <compose service>`, which keeps every run's output, one after another      |
| events                | `docker events`                                                                                 |
| exec                  | `docker compose exec <compose service> sh`                                                      |

## Keeping a diagnostic log

For every failure you diagnose, write three lines: the **symptom** (exactly what
`get` showed), the **diagnosis** (which rung explained it, and what it said), and
the **fix**. This log feeds the question every interviewer asks: tell me about
something that broke, and how you found out why.
