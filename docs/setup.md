# Setup: your own VM

The course runs on a Linux machine of your own: your **own VM**. In Session 1 you run Clusterboard in containers on it, and from Session 2 it is also your Kubernetes cluster, a one-node k3s. This guide gets it ready, once. It takes about 45 minutes.

Do the steps in order. Each ends with a **Check**: what you should see. If you see something else, stop there and read [When something goes wrong](#when-something-goes-wrong).

## What you need

- **Ubuntu 24.04**, either installed on a machine or VM of its own, or as Ubuntu under WSL on Windows 10 or 11. A cloud instance works too. Other Linux distributions and versions may work, but the course is tested on Ubuntu 24.04.
- **4 CPUs, 8 GB of memory, and 30 GB of free disk** for Ubuntu, before you start. Setup uses about 5 GB of it; `task check` wants 25 GB left after. On WSL, that means a PC with at least 16 GB: WSL gets half of it, and [WSL step 2](#wsl-2-update-wsl-and-give-ubuntu-its-share) sets that share.
- **`sudo`**: you are the administrator of this machine.
- **A GitHub account**, to keep your work in your own fork of this repo.
- **Some git.** From step 7, the guide uses a fork, two remotes, and a branch of your own. New to git? Do [Git basics](https://dbaker1298.github.io/k8s-workshop-v2/git-basics/git-basics.html), the course's pre-work, when you reach step 7.
- **A Docker Hub account**, free, for Session 2's push. You sign in to it then, with an access token, as [Images](images.md) shows.

Both amd64 (Intel and AMD) and arm64 machines work.

A Mac, or Docker Desktop on any system, won't work: the containers run inside a hidden virtual machine, out of reach of what the course teaches. On a Mac, run Ubuntu 24.04 in a VM and follow the Ubuntu track inside it.

| Your own VM | Track | Start at |
| --- | --- | --- |
| A Windows PC, running Ubuntu under WSL | **WSL** | [WSL: 1. Install WSL and Ubuntu](#wsl-1-install-wsl-and-ubuntu) |
| A machine or VM running Ubuntu 24.04 | **Ubuntu** | [Ubuntu: 1. Open a terminal](#ubuntu-1-open-a-terminal) |

After the first steps, both tracks are the same.

## WSL: 1. Install WSL and Ubuntu

You need Windows 10 version 2004 or later, or Windows 11 ([Microsoft: Install WSL](https://learn.microsoft.com/en-us/windows/wsl/install)).

1. Click **Start**, type `PowerShell`, right-click **Windows PowerShell**, and choose **Run as administrator**. Click **Yes** if Windows asks.
2. Run:

   ```powershell
   wsl --install -d Ubuntu-24.04
   ```

3. Restart your computer if it asks you to.
4. An **Ubuntu** window opens. If it doesn't, click **Start**, type `Ubuntu`, and open it. Wait while it unpacks.
5. It asks for a **new UNIX username**: type a short name in lowercase and press Enter. Then a **password**, twice. Nothing appears as you type it: that is normal. `sudo` asks for it later.

**Use this one Ubuntu for the whole course.** Every WSL distribution on a PC shares one network, so Docker or k3s in a second one gets in the way of the first.

### Check

In the Ubuntu window:

```sh
grep VERSION= /etc/os-release
```

It must print `VERSION="24.04` and a point release, such as `24.04.3 LTS`.

## WSL: 2. Update WSL, and give Ubuntu its share

Docker and k3s run as **systemd** services. Ubuntu 24.04 under WSL turns systemd on by itself, and an up-to-date WSL is what lets it.

In **PowerShell** (not as administrator):

```powershell
wsl --update
```

Then tell WSL what to give Ubuntu: 4 CPUs and 8 GB of memory, what the course needs. They go in WSL's settings file, `.wslconfig`, in your Windows home folder ([Microsoft: WSL settings](https://learn.microsoft.com/en-us/windows/wsl/wsl-config#wslconfig)). This writes the file if you have none, and opens yours in Notepad if you do:

```powershell
if (Test-Path "$env:USERPROFILE\.wslconfig") { notepad "$env:USERPROFILE\.wslconfig" } else { Set-Content -Path "$env:USERPROFILE\.wslconfig" -Value "[wsl2]`r`nmemory=8GB`r`nprocessors=4" }
```

If Notepad opens, your `.wslconfig` already has settings: keep them. Add `memory=8GB` and `processors=4` on lines of their own under its `[wsl2]` line, changing any `memory` or `processors` line already there, then save and close Notepad. Leave any `networkingMode` line as it is: the course works with either.

```powershell
wsl --shutdown
```

Then open Ubuntu again. From now on, every command in this guide runs in Ubuntu unless it says PowerShell.

### Check

```sh
ps -p 1 -o comm=
```

It must print `systemd`. Then:

```sh
nproc && free -g | awk '/Mem/ {print $2}'
```

It must print `4`, then `7` or `8`: Linux counts a little of the 8 GB for itself.

If the first check printed `init`, turn systemd on:

```sh
printf '[boot]\nsystemd=true\n' | sudo tee -a /etc/wsl.conf
```

Then run `wsl --shutdown` in PowerShell, open Ubuntu again, and check again.

Then go to [3. Install Docker Engine](#3-install-docker-engine).

## Ubuntu: 1. Open a terminal

Sign in to your Ubuntu machine and open a terminal: on a desktop, press Ctrl+Alt+T; on a cloud instance, connect with SSH as its provider describes. Every command in this guide runs there.

### Check

```sh
sudo whoami
```

It asks for your password, then must print `root`. If it says you are not in the sudoers file, this machine won't do: you need one where you are an administrator.

## 3. Install Docker Engine

If you have **Docker Desktop** on Windows, turn off its WSL integration for Ubuntu first: open Docker Desktop, then **Settings > Resources > WSL integration**, switch Ubuntu off, and click **Apply**. Otherwise the `docker` command in Ubuntu talks to Docker Desktop instead of the Docker you install now.

Download Docker's install script, then run it ([Docker: install using the convenience script](https://docs.docker.com/engine/install/ubuntu/#install-using-the-convenience-script)):

```sh
curl -fsSL https://get.docker.com -o get-docker.sh
```

```sh
sudo sh get-docker.sh
```

Let your user run `docker` without `sudo` ([Docker: Linux post-install steps](https://docs.docker.com/engine/install/linux-postinstall/)):

```sh
sudo usermod -aG docker "$USER"
```

Then close the terminal and open a new one, so the change applies. On an **Ubuntu desktop**, log out and back in instead: a new terminal window is not enough there.

### Check

```sh
docker run --rm hello-world
```

It must print `Hello from Docker!`. If it says `permission denied`, the change hasn't applied yet: open a new terminal, or on an Ubuntu desktop, log out and back in.

## 4. Install kubectl

`kubectl` is how you talk to Kubernetes. Install it from the Kubernetes project's own package repository ([Kubernetes: install kubectl on Linux](https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/#install-using-native-package-management)). Do this before your cluster exists: k3s brings a `kubectl` of its own if there is none, and that one ignores the kubeconfig the course gives you.

```sh
sudo mkdir -p -m 755 /etc/apt/keyrings
```

```sh
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.37/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
```

```sh
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.37/deb/ /' | sudo tee /etc/apt/sources.list.d/kubernetes.list
```

```sh
sudo apt-get update && sudo apt-get install -y kubectl
```

### Check

```sh
kubectl version --client
```

It must print `Client Version: v1.37` and a patch number.

## 5. Install Task

The repo keeps every repeated command as a [Task](https://taskfile.dev) task:

```sh
sh -c "$(curl --location https://taskfile.dev/install.sh)" -- -d -b ~/.local/bin
```

Then have this terminal look in `~/.local/bin`, where Task now is. Ubuntu's `~/.profile` adds that folder once it exists, and every new terminal reads it; this reads it now:

```sh
. ~/.profile
```

### Check

```sh
task --version
```

It must print a version.

## 6. Install the GitHub CLI, and sign in

The GitHub CLI, `gh`, signs this machine in to your GitHub account through your browser, with no password or token to type. Install it from GitHub's own package repository ([GitHub CLI: install on Linux](https://github.com/cli/cli/blob/trunk/docs/install_linux.md)). Copy the whole block, paste it, and press Enter:

```sh
(type -p wget >/dev/null || (sudo apt update && sudo apt install wget -y)) \
  && sudo mkdir -p -m 755 /etc/apt/keyrings \
  && out=$(mktemp) && wget -nv -O$out https://cli.github.com/packages/githubcli-archive-keyring.gpg \
  && cat $out | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null \
  && sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
  && sudo mkdir -p -m 755 /etc/apt/sources.list.d \
  && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null \
  && sudo apt update \
  && sudo apt install gh -y
```

Then sign in:

```sh
gh auth login --hostname github.com --git-protocol https --web
```

1. If it asks **Authenticate Git with your GitHub credentials?**, answer `Y`. That is what lets `git push` work later.
2. It prints a **one-time code**, such as `ABCD-1234`, and a web address, `https://github.com/login/device`. Press Enter.
3. If no browser opens, open that address in your browser yourself.
4. Sign in to GitHub if it asks, type the code, and click **Authorize**.

### Check

```sh
gh auth status
```

It must say `Logged in to github.com account` and your GitHub name.

## 7. Fork and clone the course

New to git? Stop here and do [Git basics](https://dbaker1298.github.io/k8s-workshop-v2/git-basics/git-basics.html) first: its second half uses the GitHub CLI you just signed in to, and practises this step on a repo where mistakes cost nothing.

A **fork** is your own copy of this repo on GitHub: your work goes there. This makes the fork and clones it, in one step:

```sh
cd ~
```

```sh
gh repo fork Dbaker1298/k8s-workshop-v2 --clone
```

```sh
cd ~/k8s-workshop-v2
```

Your clone has two remotes: `origin`, your fork, where you push, and `upstream`, the course, where new material comes from. Do your own work on a branch of your own, so new material never collides with it:

```sh
git switch -c my-work
```

### Check

```sh
git remote -v
```

It must list `origin` with your GitHub name, and `upstream` with `Dbaker1298`.

## 8. Make your cluster

```sh
task cluster:up
```

It asks for your password. It installs k3s, waits for it, and points `kubectl` at it ([Your cluster](cluster.md) says what you get). It takes a minute or two, and ends:

```
cluster: ready. Check everything with: task check
```

You can run it again at any time: it repairs what is missing and leaves what is right.

### Check

```sh
kubectl get pods
```

It must print `No resources found in alex namespace.`

## 9. Check your own VM

```sh
task check
```

It checks everything above, and changes nothing.

### Check

The last line must be:

```
All set. Start with Session 1: curriculum/sessions/session-01.md
```

Lines marked `NOTE` are fine. Every line marked `FIX` says what to do: do it, then run the check again.

## Open a page in your browser

Sessions name a page to open, such as Clusterboard at `http://localhost:8000` or your Ingress at `http://alex.localhost/`. Where your browser is depends on your own VM:

- **An Ubuntu desktop:** its own browser. Every address works as written.
- **WSL:** your Windows browser. WSL passes `localhost` addresses through to Ubuntu, so every address works as written, `http://alex.localhost/` included, except a NodePort: see below.
- **A cloud instance, or a VM with no desktop:** your laptop's browser, through an SSH tunnel. Connect with:

  ```sh
  ssh -L 8000:localhost:8000 -L 8081:localhost:80 YOUR-USER@YOUR-VM
  ```

  While that connection is open, `http://localhost:8000` on your laptop is port 8000 on your own VM, and `http://alex.localhost:8081/` is your Ingress. Add another `-L` for any other port a Session names.

For `*.localhost` addresses, use Chrome, Edge, or Firefox: each sends them to your own machine, with no setup.

### A NodePort

From Session 3, Clusterboard's dashboard is on a **NodePort**, a port such as `30876` that Kubernetes picks, shown in `kubectl get service web` as `8080:30876/TCP`. Use your own port in place of `30876`:

- **An Ubuntu desktop:** `http://localhost:30876`.
- **WSL:** not `localhost`. WSL passes on only ports a program listens on, and nothing listens on a NodePort: it is rules in the kernel that hand connections to a pod. Use Ubuntu's own address instead, the first one this prints:

  ```sh
  hostname -I
  ```

  Then open `http://172.25.141.104:30876`, with that address and your port. The address changes each time WSL starts, so look it up each time.
- **A cloud instance, or a VM with no desktop:** add `-L 8082:localhost:30876` to your SSH connection, and open `http://localhost:8082`. The tunnel connects on your own VM, where `localhost` reaches the NodePort. If the NodePort changes, because the Kubernetes Service was made again, reconnect with the new one.

## Each time you come back

1. Open Ubuntu, or your own VM's terminal. Docker and k3s start by themselves: give k3s a minute before your first `kubectl`. On WSL, Ubuntu shuts down a little after you close its last window, so this happens each time you open it.
2. Get the course's latest material, then bring it into your branch:

   ```sh
   cd ~/k8s-workshop-v2
   ```

   ```sh
   git switch main && git pull --ff-only upstream main && git push origin main
   ```

   ```sh
   git switch my-work && git merge main
   ```

3. Keep your work in your fork. Stage it all, except the Secret manifests, which hold Db's password from Session 3 on:

   ```sh
   git add -A && git restore --staged 'k8s/*/secret.yaml'
   ```

   ```sh
   git status
   ```

   No `secret.yaml` may be under `Changes to be committed`. Then:

   ```sh
   git commit -m "Session 1 notes" && git push -u origin my-work
   ```

## Start again, or remove it all

`task cluster:down` removes k3s, everything running on it, and the kubeconfig `task cluster:up` wrote. Docker, its images and your clone stay. `task cluster:up` makes a fresh cluster.

## When something goes wrong

Run `task check` first: most problems show up there, with what to do.

| You see | It means | Do this |
| --- | --- | --- |
| `Docker is installed but not running` | Docker stopped | `sudo systemctl start docker` |
| `permission denied` from `docker` | The `docker` group isn't applied yet | Open a new terminal, or on an Ubuntu desktop, log out and back in. If that fails, redo the `usermod` line of [step 3](#3-install-docker-engine) |
| `talking to Docker Desktop` | Docker Desktop's WSL integration is on | Turn it off, as at the start of [step 3](#3-install-docker-engine) |
| `systemd is not running` | WSL started Ubuntu without systemd | [WSL step 2](#wsl-2-update-wsl-and-give-ubuntu-its-share) |
| `kubectl is k3s's own` | k3s linked its `kubectl` before you installed one | [Step 4](#4-install-kubectl), then `task cluster:up` |
| `KUBECONFIG is set` | A setting from elsewhere overrides `~/.kube/config` | `unset KUBECONFIG`, and remove the line that sets it from `~/.bashrc` |
| `task: command not found` | Task's folder isn't on your path yet | Run `. ~/.profile`, as in [step 5](#5-install-task) |
| `Forbidden` from `kubectl` | You are `alex`, who may only work in the namespace `alex` | Expected: Session 2 explains it |

Stuck? Ask in [Discussions](https://github.com/Dbaker1298/k8s-workshop-v2/discussions), with the command you ran and everything it printed. Leave out any password or token.
