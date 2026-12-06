# Supplement setup

The supplements are optional work after a Session, done on your own VM as its
administrator. Set your own VM up with [the setup guide](setup.md) first. Then,
from your clone:

```sh
task supplement:check
```

```sh
task supplement:open
```

The first checks your own VM is ready and names the supplement track to use,
WSL or Ubuntu: follow it. Under WSL with systemd on, as the setup guide leaves
it, that is the Ubuntu track. The second opens the supplements in your browser.

## No browser on your own VM

If your own VM has no desktop, such as a cloud instance, read the supplements on
your laptop at <https://dbaker1298.github.io/k8s-workshop-v2/>, and run their
commands on your own VM.

**The supplements still install and run k3s their own way** (to be reworked:
[#83](https://github.com/Dbaker1298/k8s-workshop-v2/issues/83)). Before you start
one, remove the course's cluster with `task cluster:down`. When you are done,
clean up as the supplement says, then make the course's cluster again with
`task cluster:up`.
