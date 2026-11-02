# Student setup

Everything you need on your own laptop for this workshop. All the lab tools (Docker, kubectl, Task, Go, Node, git) are already on your **Student VM** in AWS. Your laptop only has to sign in and open a terminal on it.

Do this before the first Session. It takes about 15 minutes.

## Before you start: your terminals are recorded

**Every terminal on your Student VM is recorded, and the recording is kept for a year.** That covers everything the terminal shows: what you type, when it appears on screen, and everything a command prints.

So there is one rule for any secret on your Student VM, such as a Docker Hub token or a GitHub token:

- **Only at a prompt that hides it.** Nothing appears as you type or paste. `docker login -u YOUR-NAME` and `git push` both ask this way.
- **Never in a command.** No `docker login -p`, no token in a URL, no `export TOKEN=...`.
- **Never printed.** No `cat` or `echo` of a file or variable that holds it.

If a secret does reach your terminal, revoke it where you created it, make a new one, and tell the instructor.

## What you'll get from the instructor

- **An invitation to this GitHub repo**, with read access. It's how you're reading this page.
- Word that your access is ready. **AWS sends you no invitation email.** The first email comes during step 2, when you enter your address at the sign-in page: a one-time code from `no-reply@login.awsapps.com`. Check spam if it doesn't arrive within a couple of minutes.
- Your **Student Handle**, such as `s01-jdoe`. It's your username on the Student VM.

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
| Linux, or WSL on Windows | **Bash** |

Git Bash on Windows isn't supported: use PowerShell instead.

## 1. Install the AWS CLI and the Session Manager plugin

### Windows (PowerShell)

1. Download and run the AWS CLI installer: <https://awscli.amazonaws.com/AWSCLIV2.msi>
2. Download and run the Session Manager plugin installer: <https://s3.amazonaws.com/session-manager-downloads/plugin/latest/windows/SessionManagerPluginSetup.exe>
3. **Close and reopen PowerShell** so it picks up the new programs.

### Linux (x86_64)

Ubuntu or Debian:

```sh
sudo apt-get update && sudo apt-get install -y curl unzip
curl -fsSLo awscliv2.zip https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip && unzip -q awscliv2.zip && sudo ./aws/install
```

```sh
curl -fsSLo session-manager-plugin.deb https://s3.amazonaws.com/session-manager-downloads/plugin/latest/ubuntu_64bit/session-manager-plugin.deb && sudo dpkg -i session-manager-plugin.deb
```

Fedora, RHEL or Rocky:

```sh
sudo dnf install -y unzip
curl -fsSLo awscliv2.zip https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip && unzip -q awscliv2.zip && sudo ./aws/install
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

Run these five commands. They're the same in PowerShell and Bash.

```sh
aws configure set sso_start_url https://d-90678cadf0.awsapps.com/start --profile sl-lab-student
aws configure set sso_region us-east-1 --profile sl-lab-student
aws configure set sso_account_id 793892627935 --profile sl-lab-student
aws configure set sso_role_name StudentLab --profile sl-lab-student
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

Replace `YOUR-HANDLE` with your Student Handle.

The command is the same in PowerShell and Bash:

```sh
aws ssm start-session --profile sl-lab-student --target $(aws ec2 describe-instances --profile sl-lab-student --filters "Name=tag:sl:student,Values=YOUR-HANDLE" "Name=instance-state-name,Values=running" --query "Reservations[].Instances[].InstanceId" --output text)
```

### Check

You'll see `Starting session with SessionId: ...`, a line reading `cd ~ && exec bash -l` (that's expected), then a bash prompt in your home directory, such as `[s01-jdoe@ip-10-200-0-37 ~]$`. Run:

```sh
whoami
```

It must print your Student Handle. Type `exit` to close the terminal, or carry on with step 6.

## 6. Clone the workshop repo

In a terminal on your Student VM:

```sh
git clone git@github.com:Dbaker1298/k8s-workshop-v2.git
cd k8s-workshop-v2
```

There is nothing to create or type. The instructor has already put a read-only **deploy key** on your Student VM, and set SSH to reach GitHub at `ssh.github.com` on port 443, because the Student VM has no way out on port 22. The key opens this one repo and nothing else.

### Check

```sh
git log --oneline -1
```

It must print one commit.

### A push will be refused

A deploy key can only read, so `git push` to this repo fails with an error from GitHub. Nothing is wrong with your clone or your Student VM. Your Student VM is deleted when the workshop closes, so to keep your work, push it to a private repo of your own.

**In your laptop's browser:**

1. On GitHub, create a new **private** repo, with no README. Keep it private: the workshop's material is.
2. Go to **Settings > Developer settings > Personal access tokens > Fine-grained tokens** and generate a new token.
3. Under **Repository access**, choose **Only select repositories**, and select only that repo.
4. Under **Permissions**, set **Contents** and **Workflows** to **Read and write**. This repo holds a GitHub Actions workflow, and GitHub refuses a push containing one without the second permission.
5. Give it an expiry soon after the workshop ends, and copy it. GitHub shows it only once.

**In a terminal on your Student VM,** replacing `YOUR-GITHUB-NAME` and `YOUR-REPO`:

```sh
git remote add mine https://github.com/YOUR-GITHUB-NAME/YOUR-REPO.git
git push mine HEAD:main
```

Git asks for a username and a password. The username is your GitHub name. The password is the token: paste it at the prompt, and nothing appears, which is what the rule above asks for. Git asks again on each push, so keep the token somewhere safe on your laptop. Don't have git store it on the Student VM.

## 7. Forward a port to your laptop

Clusterboard under compose serves its dashboard on your Student VM, on port 8000. To open it in your laptop's browser, forward that port. Clusterboard runs **on the Student VM**, in your step 5 terminal, never on your laptop.

First find your Student VM's instance ID. The command is the same in PowerShell and Bash:

```sh
aws ec2 describe-instances --profile sl-lab-student --filters "Name=tag:sl:student,Values=YOUR-HANDLE" "Name=instance-state-name,Values=running" --query "Reservations[].Instances[].InstanceId" --output text
```

It prints one ID, such as `i-0abc123def4567890`. It changes if your Student VM is rebuilt, so look it up again rather than saving it.

Then, in a **second** PowerShell or Bash window on your laptop, replacing `INSTANCE-ID` and keeping the quotes:

```sh
aws ssm start-session --profile sl-lab-student --target INSTANCE-ID --document-name AWS-StartPortForwardingSession --parameters "portNumber=8000,localPortNumber=18000"
```

`portNumber` is the port on the Student VM. `localPortNumber` is the one on your laptop: a different number avoids clashing with anything already running locally. Leave it running and open <http://localhost:18000>. Press Ctrl+C in that window to close the forward.

## 8. Forward a port to the cluster

In the Kubernetes labs Clusterboard runs on the cluster, not on your Student VM. To open it in your laptop's browser, forward a port to a node. The forward still goes through your own Student VM, so use the same `INSTANCE-ID` as in step 7.

For Clusterboard behind an Ingress, whose host is `YOUR-NAMESPACE.localhost` (your namespace is named after your Student Handle), forward port 80, in a **second** PowerShell or Bash window:

```sh
aws ssm start-session --profile sl-lab-student --target INSTANCE-ID --document-name sl-workshop-port-forward --parameters "host=10.200.0.10,portNumber=80,localPortNumber=18081"
```

Leave it running and open `http://YOUR-NAMESPACE.localhost:18081` in Chrome, Edge or Firefox.

For a NodePort Kubernetes Service, put its port (between 30000 and 32767) in `portNumber` and use `localPortNumber=18082`, then open <http://localhost:18082>.

`host` can be any node, and `10.200.0.10` always is one. Any host that isn't a node, or any other port, is refused.

## 9. Final check

Do this once, a few days before the workshop, so there's time to fix anything.

- [ ] Steps 1, 4, 5 and 6 each showed what their **Check** said.
- [ ] In a terminal, `docker run --rm hello-world` prints `Hello from Docker!`
- [ ] `go version`, `node --version`, `task --version` and `kubectl version --client` each print a version.
- [ ] Ctrl+C stops `sleep 30` without closing the terminal.
- [ ] With `docker run --rm -p 8000:80 nginx:alpine` running in a terminal, the step 7 forward shows **Welcome to nginx!** at <http://localhost:18000>. Press Ctrl+C in both afterwards.

Stuck? Send the instructor the command you ran and everything it printed, with any secret left out.

## Good to know

- **A terminal closes after 20 minutes idle, and after 3 hours in any case.** Your work on the Student VM is kept. Just open a new one.
- **Your Student VM is only running during Lab Hours.** Outside them, the command in step 5 finds no instance.
- **If `aws` says `SessionManagerPlugin is not found`,** your PowerShell or Bash window opened before the plugin was installed. Close every window, including Windows Terminal or VS Code if you opened it from there, and open a new one. `session-manager-plugin` must then print its success message.
- **If `aws` says your token has expired,** run step 4 again.
- **If step 5 says `AccessDeniedException`,** check that you used your own handle. You can only reach your own Student VM.
- **If step 5 says `argument --target: expected one argument`,** the lookup found no Student VM. Check you replaced `YOUR-HANDLE` with your own handle, and that it's Lab Hours.
- **The Student VM has no AWS CLI, and you can't use `sudo` there.** You work with Docker and Kubernetes, not AWS, and you don't need root.
- **Your access ends shortly after the last Session.** Your Student VM is deleted when the workshop closes, so push anything you want to keep to your own repo first, as in step 6.
