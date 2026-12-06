# Supplement setup

The supplements are optional work after a Session, done on your own VM as its
administrator. They use the course's own cluster: the Session 1 supplement
uses Docker, and the others use your cluster as `admin`, in the namespace
`default`, beside your own work in `alex`. Set your own VM up with
[the setup guide](setup.md) first, and make your cluster with
`task cluster:up`. Then, from your clone:

```sh
task supplement:check
```

```sh
task supplement:open
```

The first checks your own VM is ready: Docker under systemd, and your cluster
up. The second opens the supplements in your browser.

Each supplement ends by cleaning up what it made. The Session 4 supplement
turns ServiceLB on for a while, and its clean-up runs `task cluster:up` to turn
it off again.

## No browser on your own VM

If your own VM has no desktop, such as a cloud instance, read the supplements on
your laptop at <https://dbaker1298.github.io/k8s-workshop-v2/>, and run their
commands on your own VM.
