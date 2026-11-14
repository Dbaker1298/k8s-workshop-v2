# Supplement setup

The **supplements** are optional work after Sessions 1 and 2, on a Linux machine of your own: your **own VM**. They need `sudo`, which your Student VM doesn't give. This guide gets your own VM ready, and opens the supplements in your browser. It takes about 45 minutes, once.

Nothing here touches your Student VM, and nothing here is recorded. It is all on your own machine, and it is optional: nothing in the workshop depends on it.

Do the steps in order. Each ends with a **Check**: what you should see. If you see something else, stop there and read [When something goes wrong](#when-something-goes-wrong).

## Which track?

| Your own VM                                                       | Track      | Start at                                  |
| ----------------------------------------------------------------- | ---------- | ----------------------------------------- |
| A Windows laptop or PC. You will run Ubuntu inside it, under WSL. | **WSL**    | [WSL: 1. Install WSL](#wsl-1-install-wsl-and-ubuntu) |
| An Ubuntu machine you have `sudo` on: a VM, or a cloud instance, version 22.04 or later. | **Ubuntu** | [Ubuntu: 1. Open a terminal](#ubuntu-1-open-a-terminal) |

A Mac, or Docker Desktop on any system, won't work: there, every container runs inside a hidden virtual machine, out of reach of the commands the supplements teach. Most of you are on Windows: take the WSL track.

## WSL: 1. Install WSL and Ubuntu

Skip this step if you already have Ubuntu under WSL. Go to [step 2](#wsl-2-open-ubuntu-and-update-wsl).

You need Windows 10 version 2004 or later, or Windows 11 ([Microsoft: Install WSL](https://learn.microsoft.com/en-us/windows/wsl/install)).

1. Click **Start**, type `PowerShell`, right-click **Windows PowerShell**, and choose **Run as administrator**. Click **Yes** if Windows asks.
2. Run:

   ```powershell
   wsl --install
   ```

3. Restart your computer when it finishes.
4. After the restart, an **Ubuntu** window opens by itself. If it doesn't, click **Start**, type `Ubuntu`, and open it. Wait while it unpacks.
5. It asks for a **new UNIX username**: type a short name in lowercase, such as `alex`, and press Enter. Then a **password**, twice. Nothing appears as you type the password: that is normal. Remember it: `sudo` asks for it in later steps.

### Check

In the Ubuntu window:

```sh
whoami
```

It must print the username you chose.

## WSL: 2. Open Ubuntu, and update WSL

From now on, **Ubuntu** means the Ubuntu window: **Start**, type `Ubuntu`, open it. Every command in this guide runs there, except this one, which runs in **PowerShell** (not as administrator):

```powershell
wsl --update
```

Then close every Ubuntu window, and in PowerShell run:

```powershell
wsl --shutdown
```

Open Ubuntu again.

### Check

In PowerShell:

```powershell
wsl --list --verbose
```

Ubuntu's row must say `2` under **VERSION**.

Then go to [3. Install Docker Engine](#3-install-docker-engine).

## Ubuntu: 1. Open a terminal

Sign in to your Ubuntu machine and open a terminal: on a desktop, press Ctrl+Alt+T; on a cloud instance, connect with SSH as its provider describes. Every command in this guide runs there.

### Check

```sh
sudo whoami
```

It asks for your password, then must print `root`. If it says you are not in the sudoers file, this machine won't do: you need one where you are an administrator.

Then go to [3. Install Docker Engine](#3-install-docker-engine).

## 3. Install Docker Engine

If you have **Docker Desktop** on Windows, turn off its WSL integration for Ubuntu first: open Docker Desktop, then **Settings > Resources > WSL integration**, switch Ubuntu off, and click **Apply**. Otherwise the `docker` command in Ubuntu talks to Docker Desktop instead of the Docker you install now.

Download Docker's install script, then run it. It asks for your password ([Docker: install using the convenience script](https://docs.docker.com/engine/install/ubuntu/#install-using-the-convenience-script)):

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

Start Docker. On **WSL**:

```sh
sudo service docker start
```

On **Ubuntu**, Docker started by itself. Then, on either:

```sh
docker run --rm hello-world
```

It must print `Hello from Docker!`. If it says `permission denied`, the change hasn't applied yet: open a new terminal, or on an Ubuntu desktop, log out and back in.

## 4. Install Task

```sh
sh -c "$(curl --location https://taskfile.dev/install.sh)" -- -d -b ~/.local/bin
```

Then have this terminal look in `~/.local/bin`, where Task now is. Ubuntu's `~/.profile` adds that folder once it exists, and every new Ubuntu window reads it; this reads it now ([Task: installation](https://taskfile.dev/docs/installation)):

```sh
. ~/.profile
```

### Check

```sh
task --version
```

It must print a version.

## 5. Install the GitHub CLI, and sign in

The workshop repo is private, and you were given access to it with your GitHub account, for the duration of the workshop. The GitHub CLI, `gh`, signs this machine in to your account through your browser, with no password or token to type.

Install it from GitHub's own package repository. Ubuntu's package is too old to sign in ([GitHub CLI: install on Linux](https://github.com/cli/cli/blob/trunk/docs/install_linux.md)). Copy the whole block, paste it, and press Enter. It asks for your password:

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

1. If it asks **Authenticate Git with your GitHub credentials?**, answer `Y`. That is what lets `git pull` work later.
2. It prints a **one-time code**, such as `ABCD-1234`, and a web address, `https://github.com/login/device`. Press Enter.
3. If no browser opens, open that address in your browser yourself.
4. Sign in to GitHub if it asks, type the code, and click **Authorize**.

### Check

```sh
gh auth status
```

It must say `Logged in to github.com account` and your GitHub name.

## 6. Clone the workshop repo

```sh
cd ~
```

```sh
gh repo clone Dbaker1298/k8s-workshop-v2
```

```sh
cd ~/k8s-workshop-v2
```

### Check

```sh
git log --oneline -1
```

It must print one commit. If the clone says the repository was not found, your GitHub account doesn't have access yet: ask the instructor.

## 7. Check your own VM

The repo holds a check that tests everything above and tells you, in plain words, what to fix. It changes nothing.

```sh
task supplement:check
```

### Check

The last line must start `All set`, and name your track:

```
All set. Use the WSL track of each supplement. Open them with: task supplement:open
```

Lines marked `NOTE` are fine. Every line marked `FIX` says what to do: do it, then run the check again.

## 8. Open the supplements

```sh
task supplement:open
```

On **WSL**, the supplements open in your Windows browser. On an **Ubuntu desktop**, in its browser. With no desktop, it tells you to read them on your laptop instead: see [No browser on your own VM](#no-browser-on-your-own-vm).

### Check

Your browser shows a page titled **Supplements**, with a row for each Session. Click your track in the Session 1 row. Each supplement starts with a step 0 that builds what it needs: start there.

If no browser window appeared on WSL, the command printed an address starting `\\wsl.localhost\`. Paste it into your browser's address bar.

## Each time you come back

The instructor adds and updates material all through the workshop, so pull every time:

1. Open Ubuntu, or your Ubuntu machine's terminal.
2. On **WSL** only, start Docker: `sudo service docker start`.
3. Go to the repo, and pull:

   ```sh
   cd ~/k8s-workshop-v2
   ```

   ```sh
   git pull --ff-only
   ```

4. Open the supplements: `task supplement:open`. Reload any page you already have open.

Your access to the repo ends shortly after the last Session, as on your Student VM. Your clone stays, but stops updating.

## No browser on your own VM

If your own VM has no desktop, such as a cloud instance, read the pages on your laptop, and run their commands on your own VM:

1. In your laptop's browser, open <https://github.com/Dbaker1298/k8s-workshop-v2>, and sign in to GitHub if it asks.
2. Click the green **Code** button, then **Download ZIP**.
3. Unzip it. Open the folder `curriculum`, then `supplemental`, and double-click `index.html`.

The ZIP is a copy: it does not update. Download it again when the material changes, which is often. It is private material: keep it on your laptop, and don't share it.

## When something goes wrong

Run `task supplement:check` first: most problems show up there, with what to do.

| You see                                                  | It means                                   | Do this                                                                    |
| -------------------------------------------------------- | ------------------------------------------ | -------------------------------------------------------------------------- |
| `Docker is installed but not running`                    | Docker stopped, usually because WSL restarted | WSL: `sudo service docker start`. Ubuntu: `sudo systemctl start docker`  |
| `your user may not use it without sudo`, or `permission denied` | The `docker` group isn't applied yet  | Open a new terminal, or on an Ubuntu desktop, log out and back in. If that fails, redo the `usermod` line of [step 3](#3-install-docker-engine) |
| `talking to Docker Desktop`                              | Docker Desktop's WSL integration is on     | Turn it off, as at the start of [step 3](#3-install-docker-engine)          |
| `This WSL uses cgroup v1`                                | WSL is out of date                         | [Step 2](#wsl-2-open-ubuntu-and-update-wsl) again                          |
| `Your clone is … behind`                                 | There is newer material                    | `git pull --ff-only`                                                       |
| `task: command not found`                                | Task's folder isn't on your path yet       | Run `. ~/.profile`, as in [step 4](#4-install-task)                          |
| `repository not found` when cloning                      | Your GitHub account has no access yet      | Ask the instructor                                                         |

Stuck? Send the instructor the command you ran and everything it printed. Leave out any password or token.
