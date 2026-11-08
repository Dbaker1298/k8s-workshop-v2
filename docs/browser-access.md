# Browser access

Nothing in the workshop is reachable from the internet, so your laptop's browser reaches a page through a **forward**: a connection from a port on your laptop, through Session Manager, to a port on your Student VM or a node. This page holds every forward. Session steps give a target and a URL, and you find the command here.

Run these on your **laptop**, in PowerShell, the Mac's Terminal or Bash, not in a terminal on your Student VM. The commands are the same on every laptop. Sign in first, as in [step 4 of the setup guide](student-setup.md#4-sign-in-from-the-cli).

Each forward runs in a new window, and a new window doesn't know your handle. So in each one, first save it as in [step 5 of the setup guide](student-setup.md#5-open-a-terminal-on-your-student-vm). PowerShell:

```powershell
$handle = "YOUR-HANDLE"
```

Mac or Linux:

```sh
handle=YOUR-HANDLE
```

| Target                     | On the VM or node | On the laptop | Open                                      |
| -------------------------- | ----------------- | ------------- | ----------------------------------------- |
| Clusterboard under compose | VM `8000`         | `18000`       | `http://localhost:18000`                  |
| Ingress                    | node `80`         | `18081`       | `http://<your namespace>.localhost:18081` |
| NodePort                   | node `<the port>` | `18082`       | `http://localhost:18082`                  |

Each forward needs a window of its own. Save your handle, paste the command, and leave it running. Press Ctrl+C in that window to close the forward.

## Clusterboard under compose

With your handle saved:

```sh
aws ssm start-session --profile sl-lab-student --target $(aws ec2 describe-instances --profile sl-lab-student --filters "Name=tag:sl:student,Values=$handle" "Name=instance-state-name,Values=running" --query "Reservations[].Instances[].InstanceId" --output text) --document-name AWS-StartPortForwardingSession --parameters "portNumber=8000,localPortNumber=18000"
```

Open <http://localhost:18000>. Clusterboard runs on your Student VM, never on your laptop.

## Ingress

With your handle saved:

```sh
aws ssm start-session --profile sl-lab-student --target $(aws ec2 describe-instances --profile sl-lab-student --filters "Name=tag:sl:student,Values=$handle" "Name=instance-state-name,Values=running" --query "Reservations[].Instances[].InstanceId" --output text) --document-name sl-workshop-port-forward --parameters "host=10.200.0.10,portNumber=80,localPortNumber=18081"
```

Open `http://<your namespace>.localhost:18081` in Chrome, Edge, or Firefox. Your namespace is named after your Student Handle.

## NodePort

`kubectl get service web`, in a terminal on your Student VM, shows the port, between 30000 and 32767: in `8080:32063/TCP`, it is `32063`. With your handle saved, save the port too. Change `YOUR-PORT` to the port. PowerShell:

```powershell
$port = "YOUR-PORT"
```

Mac or Linux:

```sh
port=YOUR-PORT
```

Then:

```sh
aws ssm start-session --profile sl-lab-student --target $(aws ec2 describe-instances --profile sl-lab-student --filters "Name=tag:sl:student,Values=$handle" "Name=instance-state-name,Values=running" --query "Reservations[].Instances[].InstanceId" --output text) --document-name sl-workshop-port-forward --parameters "host=10.200.0.10,portNumber=$port,localPortNumber=18082"
```

Open <http://localhost:18082>.

### When the NodePort changes

Kubernetes picks a new port when `web` is recreated, as it is in each of Session 4's troubleshooting rounds. The old forward still points at the old port, so the page can stop opening even when Clusterboard is healthy. If that port has gone to another student, you may even see their dashboard. Each time:

1. Run `kubectl get service web` again, for the new port.
2. Press Ctrl+C in the forward's window.
3. Save the new port, as above, then run the command again.

The URL stays <http://localhost:18082>.

## Which nodes a forward can reach

`10.200.0.10` is always a node, and a forward to any node works: a NodePort is open on all of them, and the ingress controller runs on all of them. Any host that isn't a node, or any port other than `80` or one in the NodePort range, is refused.

`web-lb` has no forward. Check it with `curl` from your Student VM.

## When a page will not open

**Check the forward before anything else.** A closed forward is not a Clusterboard failure, and the [diagnostic ladder](diagnostic-ladder.md) will not find it, because nothing is wrong on the cluster or your Student VM.

| What you see                                                                | What it means                                          | What to do                                         |
| --------------------------------------------------------------------------- | ------------------------------------------------------ | -------------------------------------------------- |
| The forward's window is back at a prompt, and the browser cannot connect    | The forward has closed                                 | Run its command again                              |
| The window is still running, and the page never loads, or the window prints an error when you refresh | The forward is stale: what it points at has gone or moved | Press Ctrl+C, check the port, and run its command again |
| `aws` says your token has expired                                           | Your sign-in has ended                                 | [Sign in again](student-setup.md#4-sign-in-from-the-cli), then run the command again |
| `argument --target: expected one argument`                                  | The lookup found no Student VM                         | [Sign in again](student-setup.md#4-sign-in-from-the-cli) if `aws` also says your token has expired. Otherwise check the handle you saved in this window, and that it is Lab Hours |
| `InvalidParameters`                                                         | The host isn't a node, or the port is outside the NodePort range | Check the port against `kubectl get service web`   |

Reopening a forward changes nothing on your Student VM or the cluster. If the page still fails with a fresh forward running, the forward isn't the problem: test from your Student VM, and climb the ladder.
