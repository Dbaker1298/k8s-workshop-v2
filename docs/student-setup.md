# Student setup

Everything you need on your own laptop for this workshop. All the lab tools (Docker, kubectl, Task, Go, Node, git) are already on your **Student VM** in AWS. Your laptop only has to sign in and open a terminal on it.

Steps 1 to 4 take about 15 minutes, and you can do them any time before the first Session. Steps 5 to 9 need your Student VM running: the instructor tells you when it is, on the evening of the first Session, before it starts.

## Before you start: your terminals are recorded

**Every terminal on your Student VM is recorded, and the recording is kept for a year.** That covers everything the terminal shows: what you type, when it appears on screen, and everything a command prints.

So there is one rule for any secret on your Student VM, such as a Docker Hub token or a GitHub token:

- **Only at a prompt that hides it.** Nothing appears as you type or paste. `docker login -u YOUR-NAME` and `git push` both ask this way.
- **Never in a command.** No `docker login -p`, no token in a URL, no `export TOKEN=...`.
- **Never printed.** No `cat` or `echo` of a file or variable that holds it.

One exception, on purpose: Db's workshop password, the one you make up for the Secret `db` in Session 3. That Session prints it, to show that a Secret is encoded, not encrypted. It protects nothing but your own lab, so use it nowhere else. A Docker Hub or GitHub token is never the exception.

If a secret does reach your terminal, revoke it where you created it, make a new one, and tell the instructor.

## What you'll get

- **An email from GitHub inviting you to this repo**, with read access. It's the only invitation email in the workshop, and accepting it is how you're reading this page.
- **Your Student Handle**, listed next to your name in [Student Handles](student-handles.md). It's usually your first name in lower case, such as `alex`. It's your username on the Student VM, and several commands below need it.
- **No email from AWS until you ask for one.** Being added to the workshop sends nothing. Your AWS access is ready by the time you can read this page. In step 2 you open the sign-in page and enter the email address listed next to your name in [Student Handles](student-handles.md). Only then does AWS email you a one-time code, from `no-reply@login.awsapps.com`. Check spam if it doesn't arrive within a couple of minutes.

## What you need

- **AWS CLI version 2.**
- **The AWS Session Manager plugin**, which the CLI uses to open a terminal.
- **Chrome, Edge, or Firefox.** Session 4 opens Clusterboard at a `*.localhost` address, and these browsers send any such name to your own laptop. Others may not, and then the page won't open.
- **An authenticator app** on your phone, such as Google Authenticator, Microsoft Authenticator or 1Password, or a passkey or security key.
- **A network that allows outbound HTTPS.** Some corporate networks block the connection a terminal uses. If you can, test from the network you'll use on the day.

You don't need an SSH client, SSH keys, Docker or kubectl on your laptop.

Use one of these on your laptop throughout:

| Your laptop | Use |
|---|---|
| Windows | **PowerShell**, on its own or in Windows Terminal |
| Mac | **Terminal**, which runs zsh |
| Linux, or WSL on Windows | **Bash** |

Git Bash on Windows isn't supported: use PowerShell instead.

Each box below holds one command. Copy it, paste it, press Enter, and wait for it to finish before the next one.

## 1. Install the AWS CLI and the Session Manager plugin

### Windows (PowerShell)

1. Download and run the AWS CLI installer: <https://awscli.amazonaws.com/AWSCLIV2.msi>
2. Download and run the Session Manager plugin installer: <https://s3.amazonaws.com/session-manager-downloads/plugin/latest/windows/SessionManagerPluginSetup.exe>
3. **Close and reopen PowerShell** so it picks up the new programs.

### Mac

The AWS CLI, then the Session Manager plugin. Each `sudo` asks for your Mac's password.

```sh
curl -fsSLo AWSCLIV2.pkg https://awscli.amazonaws.com/AWSCLIV2.pkg
```

```sh
sudo installer -pkg AWSCLIV2.pkg -target /
```

For the plugin, download the installer for your Mac's chip. Find the chip in the Apple menu, under **About This Mac**: "Apple M1" or later is Apple silicon, and "Intel" is Intel.

Apple silicon:

```sh
curl -fsSLo session-manager-plugin.pkg https://s3.amazonaws.com/session-manager-downloads/plugin/latest/mac_arm64/session-manager-plugin.pkg
```

Intel:

```sh
curl -fsSLo session-manager-plugin.pkg https://s3.amazonaws.com/session-manager-downloads/plugin/latest/mac/session-manager-plugin.pkg
```

Then, on either:

```sh
sudo installer -pkg session-manager-plugin.pkg -target /
```

```sh
sudo mkdir -p /usr/local/bin
```

```sh
sudo ln -sf /usr/local/sessionmanagerplugin/bin/session-manager-plugin /usr/local/bin/session-manager-plugin
```

**Close and reopen Terminal** so it picks up the new programs.

### Linux (x86_64)

Ubuntu or Debian:

```sh
sudo apt-get update
```

```sh
sudo apt-get install -y curl unzip
```

```sh
curl -fsSLo awscliv2.zip https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip
```

```sh
unzip -q awscliv2.zip
```

```sh
sudo ./aws/install
```

```sh
curl -fsSLo session-manager-plugin.deb https://s3.amazonaws.com/session-manager-downloads/plugin/latest/ubuntu_64bit/session-manager-plugin.deb
```

```sh
sudo dpkg -i session-manager-plugin.deb
```

Fedora, RHEL or Rocky:

```sh
sudo dnf install -y unzip
```

```sh
curl -fsSLo awscliv2.zip https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip
```

```sh
unzip -q awscliv2.zip
```

```sh
sudo ./aws/install
```

```sh
sudo dnf install -y https://s3.amazonaws.com/session-manager-downloads/plugin/latest/linux_64bit/session-manager-plugin.rpm
```

On an ARM machine, use `awscli-exe-linux-aarch64.zip` and the `ubuntu_arm64` or `linux_arm64` plugin instead.

Don't install the CLI from your distribution's packages: they are often version 1.

### Check

```sh
aws --version
```

It must start with `aws-cli/2.`

```sh
session-manager-plugin
```

It must print `The Session Manager plugin was installed successfully.`

## 2. Sign in to AWS for the first time

1. Open <https://d-90678cadf0.awsapps.com/start> in your browser.
2. Enter **your email address** as the username.
3. AWS emails you a one-time code. Enter it, then choose a password.
4. Register your authenticator app or passkey when asked. You'll need it every time you sign in.

You should now see one AWS account, **sl-lab**, with one role, **StudentLab**.

## 3. Set up your CLI profile

Run these five commands, one at a time. They're the same on every laptop. Each prints nothing.

```sh
aws configure set sso_start_url https://d-90678cadf0.awsapps.com/start --profile sl-lab-student
```

```sh
aws configure set sso_region us-east-1 --profile sl-lab-student
```

```sh
aws configure set sso_account_id 793892627935 --profile sl-lab-student
```

```sh
aws configure set sso_role_name StudentLab --profile sl-lab-student
```

```sh
aws configure set region us-east-1 --profile sl-lab-student
```

## 4. Sign in from the CLI

Do this at the start of each Session. A sign-in lasts up to 8 hours.

```sh
aws sso login --profile sl-lab-student
```

Your browser opens. Sign in, then approve the request. If no browser opens (for example in WSL or over SSH), use:

```sh
aws sso login --profile sl-lab-student --use-device-code
```

It prints a link and a code. Open the link on any device and enter the code.

### Check

```sh
aws sts get-caller-identity --profile sl-lab-student --query Arn --output text
```

It must print a line containing `AWSReservedSSO_StudentLab` and your email address.

If it says `ForbiddenException ... No access`, the browser approved the sign-in as someone else, such as a work account already signed in to an AWS portal. Run `aws sso logout --profile sl-lab-student`, then sign in again with `--use-device-code`, and open the link in a private window.

## 5. Open a terminal on your Student VM

First, save your Student Handle in this window. Paste the line for your laptop, and change `YOUR-HANDLE` to your handle, such as `alex`. Find it in [Student Handles](student-handles.md) if you need to. A new window forgets it, so do this in every window you open.

PowerShell:

```powershell
$handle = "YOUR-HANDLE"
```

Mac or Linux:

```sh
handle=YOUR-HANDLE
```

Then open the terminal. This command is the same on every laptop:

```sh
aws ssm start-session --profile sl-lab-student --target $(aws ec2 describe-instances --profile sl-lab-student --filters "Name=tag:sl:student,Values=$handle" "Name=instance-state-name,Values=running" --query "Reservations[].Instances[].InstanceId" --output text)
```

### Check

You'll see `Starting session with SessionId: ...`, a line reading `cd ~ && exec bash -l` (that's expected), then a bash prompt in your home directory, such as `[alex@ip-10-200-0-37 ~]$`. Your Student VM runs Rocky Linux 9. Run:

```sh
whoami
```

It must print your Student Handle. Type `exit` to close the terminal, or carry on with step 6.

## 6. Clone the workshop repo

In a terminal on your Student VM:

```sh
git clone git@github.com:Dbaker1298/k8s-workshop-v2.git
```

```sh
cd ~/k8s-workshop-v2
```

There is nothing to create or type. The instructor has already put a read-only **deploy key** on your Student VM, and set SSH to reach GitHub at `ssh.github.com` on port 443, because the Student VM has no way out on port 22. The key opens this one repo and nothing else.

### Check

```sh
git log --oneline -1
```

It must print one commit.

## 7. Keep up to date, and keep your work

### The repo is private, and your access is for the workshop only

This repo is private. You can read it because you were given access for the duration of the workshop, through your GitHub account and the deploy key on your Student VM. Shortly after the last Session, both end, and your Student VM is deleted.

Its material stays private too. Don't publish it, share it, or copy it anywhere public.

### Pull, and pull often

The instructor adds and updates material for the whole of the workshop: Session documents, homework, fixes. Your clone does not update itself. Pull before every Session, before you start any homework, and whenever you come back to the repo:

```sh
cd ~/k8s-workshop-v2
```

```sh
git pull --ff-only
```

It prints `Already up to date.`, or the files that changed. If it refuses because a file you changed would be overwritten, set your changes aside, pull, and bring them back:

```sh
git stash
```

```sh
git pull --ff-only
```

```sh
git stash pop
```

### A push will be refused

A deploy key can only read, so `git push` to this repo fails with an error from GitHub:

```
ERROR: The key you are authenticating with has been marked as read only.
fatal: Could not read from remote repository.

Please make sure you have the correct access rights
and the repository exists.
```

Nothing is wrong with your clone or your Student VM. To keep your own work, push it to a repo of your own instead.

### Keep your work in a repo of your own

There are two ways. Both stay private.

| | A copy in a new private repo | A fork |
| --- | --- | --- |
| How | Create an empty private repo, and push your clone to it | **Fork** on this repo's GitHub page |
| After the workshop | Yours to keep | Deleted when your access ends: [GitHub deletes forks of a private repo](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/working-with-forks/about-permissions-and-visibility-of-forks) when someone loses access to it |
| Use it if | You want your work after the workshop | You want it only during the workshop |

If you're not sure, make the copy. The steps are the same for both, except the first.

**In your laptop's browser:**

1. On GitHub, create a new **private** repo, with no README. Keep it private: the workshop's material is. If you chose a fork, skip this: your fork is the repo.
2. Open your **account** settings, not the repo's: click your profile picture at the top right, then **Settings**. At the bottom of the left-hand menu, choose **Developer settings > Personal access tokens > Fine-grained tokens**, then **Generate new token**.
3. Give the token a name, and set **Expiration** to a date soon after the workshop ends.
4. Under **Repository access**, choose **Only select repositories**, and select only your new repo, or your fork.
5. Under **Permissions**, choose **Add permissions**, and add **Contents** and **Workflows**. Set both to **Read and write**. This repo holds a GitHub Actions workflow, and GitHub refuses a push containing one without the second permission.
6. Click **Generate token** at the bottom of the page, then **Generate token** again in the box that opens.
7. Copy the token. GitHub shows it only once.

**In a terminal on your Student VM,** go into the workshop repo first:

```sh
cd ~/k8s-workshop-v2
```

Save your GitHub name and your repo's name, or your fork's (`k8s-workshop-v2` unless you renamed it). Change `YOUR-GITHUB-NAME` and `YOUR-REPO`:

```sh
github_name=YOUR-GITHUB-NAME
```

```sh
repo=YOUR-REPO
```

Then add your repo, and push to it:

```sh
git remote add mine "https://github.com/$github_name/$repo.git"
```

```sh
git push mine HEAD:main
```

Git asks for a username and a password. The username is your GitHub name. The password is the token: paste it at the prompt, and nothing appears, which is what the rule above asks for. Git asks again on each push, so keep the token somewhere safe on your laptop. Don't have git store it on the Student VM.


From then on, pull from this repo and push to yours:

```sh
git pull --ff-only
```

```sh
git push mine HEAD:main
```

## 8. Forward a port to your laptop

Your laptop's browser reaches a page in the workshop through a **forward**. Each Session names the target and the URL, and [Browser access](browser-access.md) holds the command for every target, and what to do when a forward closes.

Clusterboard runs **on the Student VM** or on the cluster, never on your laptop. A forward runs in a **second** window on your laptop, beside your step 5 terminal, so save your handle in it first, as in step 5.

## 9. Final check

Do this once your Student VM is running, before the first Session starts. Steps 1 to 4 you can check days ahead.

- [ ] Steps 1, 4, 5 and 6 each showed what their **Check** said.
- [ ] In a terminal, `docker run --rm hello-world` prints `Hello from Docker!`
- [ ] `go version`, `node --version`, `task --version` and `kubectl version --client` each print a version.
- [ ] Ctrl+C stops `sleep 30` without closing the terminal.
- [ ] With `docker run --rm -p 8000:80 nginx:alpine` running in a terminal, the [forward for Clusterboard under compose](browser-access.md#clusterboard-under-compose) shows **Welcome to nginx!** at <http://localhost:18000>. Press Ctrl+C in both afterwards.

Stuck? Send the instructor the command you ran and everything it printed, with any secret left out.

## Good to know

- **A terminal closes after 20 minutes idle, and after 3 hours in any case.** Your work on the Student VM is kept. Just open a new one.
- **Your Student VM is only running during Lab Hours.** Outside them, the command in step 5 finds no instance.
- **If `aws` says `SessionManagerPlugin is not found`,** your PowerShell, Terminal or Bash window opened before the plugin was installed. Close every window, including Windows Terminal or VS Code if you opened it from there, and open a new one. `session-manager-plugin` must then print its success message.
- **If `aws` says your token has expired,** run step 4 again.
- **If step 5 says `AccessDeniedException`,** check that you used your own handle. You can only reach your own Student VM.
- **If step 5 says `argument --target: expected one argument`,** the lookup found no Student VM. Check you saved your own handle in this window, as in step 5, and that it's Lab Hours.
- **The Student VM has no AWS CLI, and you can't use `sudo` there.** You work with Docker and Kubernetes, not AWS, and you don't need root.
- **Your access ends shortly after the last Session.** Your Student VM is deleted when the workshop closes, so push anything you want to keep to your own repo first, as in step 7.
