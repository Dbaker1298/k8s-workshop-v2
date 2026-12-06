#!/usr/bin/env bash
# Checks that your own VM is ready for the course, in plain words: one line per
# check, OK, NOTE or FIX, and for each FIX what to do. It changes nothing, and
# needs no sudo.
#
# Run it from the clone: task check
set -uo pipefail

guide="docs/setup.md"
fixes=0

ok() { printf '  OK    %s\n' "$1"; }
note() { printf '  NOTE  %s\n' "$1"; }
fix() {
  printf '  FIX   %s\n        → %s\n' "$1" "$2"
  fixes=$((fixes + 1))
}

echo "Checking this machine for the course:"
echo

# The machine.
if [ "$(uname -s)" != Linux ]; then
  echo "  FIX   This is $(uname -s), not Linux. The course runs on Ubuntu, or Ubuntu under WSL."
  exit 1
fi
if grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; then
  where="Ubuntu under WSL"
else
  where="Ubuntu"
fi
# shellcheck disable=SC1091
version="$(. /etc/os-release 2>/dev/null && echo "${ID:-?} ${VERSION_ID:-?}")"
case "$version" in
  "ubuntu 24.04") ok "$where 24.04, on $(uname -m)" ;;
  ubuntu*) note "$where ${version#ubuntu }: the course is tested on 24.04, which is safest" ;;
  *) note "This is $version, not Ubuntu: it may work, but the course is tested on Ubuntu 24.04" ;;
esac

cpus="$(nproc)"
mem_gb="$(awk '/MemTotal/ {printf "%d", ($2 / 1048576) + 0.5}' /proc/meminfo)"
disk_gb="$(df -BG --output=avail "$HOME" | awk 'NR == 2 {print $1 + 0}')"
if [ "$cpus" -ge 4 ] && [ "$mem_gb" -ge 8 ]; then
  ok "$cpus CPUs and ${mem_gb} GB of memory"
else
  note "$cpus CPUs and ${mem_gb} GB of memory, under the 4 CPUs and 8 GB the course expects: some steps may be slow or fail. $guide: \"What you need\""
fi
# The guide asks for 30 GB free before setup, which then uses about 5: Docker,
# kubectl, k3s and its images. 25 GB left is what the Sessions' images, builds
# and volumes need.
if [ "$disk_gb" -ge 25 ]; then
  ok "${disk_gb} GB of disk free"
else
  fix "Only ${disk_gb} GB of disk free, under the 25 GB the Sessions need after setup" \
    "Free some space, or give your own VM a bigger disk. $guide: \"What you need\""
fi

if [ "$(ps -p 1 -o comm= 2>/dev/null)" = systemd ]; then
  ok "systemd is running"
else
  fix "systemd is not running, and Docker and k3s run as its services" \
    "$guide: \"Turn on systemd\""
fi

if [ "$(id -u)" -eq 0 ]; then
  fix "You are root" "Use your own user, one that may use sudo"
elif id -nG | grep -qwE 'sudo|admin'; then
  ok "You can use sudo"
else
  fix "Your user may not use sudo" "Use a machine where you are an administrator"
fi

# Docker Engine: running, usable without sudo, and not Docker Desktop.
if ! command -v docker >/dev/null 2>&1; then
  fix "Docker is not installed" "$guide: \"Install Docker Engine\""
else
  info="$(docker info --format '{{.CgroupVersion}}|{{.OperatingSystem}}' 2>&1)"
  case "$info" in
    *"permission denied"*)
      fix "Docker is running, but your user may not use it without sudo" \
        "Open a new terminal (on an Ubuntu desktop, log out and back in). If that fails: $guide: \"Install Docker Engine\""
      ;;
    *"Cannot connect"* | *"failed to connect"* | *"Is the docker daemon running"*)
      fix "Docker is installed but not running" "Run: sudo systemctl start docker"
      ;;
    *"Docker Desktop"*)
      fix "The docker command is talking to Docker Desktop" \
        "$guide: \"Install Docker Engine\", the note on Docker Desktop"
      ;;
    2"|"*) ok "Docker Engine is running, with cgroup v2, and you can use it without sudo" ;;
    1"|"*)
      fix "Docker runs with cgroup v1, which the course does not cover" \
        "On WSL, in PowerShell: wsl --update, then wsl --shutdown. Otherwise use Ubuntu 22.04 or later"
      ;;
    *) fix "Docker did not answer as expected: $info" "$guide: \"Install Docker Engine\"" ;;
  esac
fi

# kubectl: your own, not k3s's link, which ignores ~/.kube/config.
kubectl_path="$(command -v kubectl 2>/dev/null || true)"
if [ -z "$kubectl_path" ]; then
  fix "kubectl is not installed" "$guide: \"Install kubectl\""
elif [ "$(readlink -f "$kubectl_path")" = /usr/local/bin/k3s ]; then
  fix "kubectl is k3s's own, which ignores ~/.kube/config" \
    "$guide: \"Install kubectl\", then run task cluster:up again"
else
  ok "kubectl $(kubectl version --client -o json 2>/dev/null | sed -n 's/.*"gitVersion": "\(v[^"]*\)".*/\1/p' | head -1)"
fi

ok "Task is installed"

if ! command -v gh >/dev/null 2>&1; then
  fix "The GitHub CLI is not installed" "$guide: \"Install the GitHub CLI\""
elif gh auth status >/dev/null 2>&1; then
  ok "The GitHub CLI is signed in"
else
  fix "The GitHub CLI is not signed in" "Run: gh auth login --web"
fi

# The clone: your fork, with the course repo as upstream.
if git remote get-url upstream >/dev/null 2>&1; then
  ok "Your clone has the course repo as upstream"
  if timeout 30 env GIT_TERMINAL_PROMPT=0 git fetch --quiet upstream main 2>/dev/null; then
    behind="$(git rev-list --count HEAD..upstream/main 2>/dev/null || echo 0)"
    if [ "$behind" -eq 0 ]; then
      ok "Your clone has the course's latest material"
    else
      note "The course has $behind newer commit(s). $guide: \"Each time you come back\""
    fi
  fi
else
  note "This clone has no upstream remote, so it isn't a clone of your fork. $guide: \"Fork and clone the course\""
fi

# The cluster.
if [ -n "${KUBECONFIG:-}" ]; then
  fix "KUBECONFIG is set in this shell, to $KUBECONFIG, so kubectl ignores ~/.kube/config" \
    "Run: unset KUBECONFIG, and remove any line setting it from ~/.bashrc"
fi
k3s_state="$(systemctl is-active k3s 2>/dev/null || true)"
if [ "$k3s_state" = activating ]; then
  fix "k3s is still starting, as it does for a minute after Ubuntu starts" \
    "Wait a minute, then run task check again"
elif [ "$k3s_state" != active ]; then
  if command -v k3s >/dev/null 2>&1; then
    fix "k3s is installed but not running" "Run: sudo systemctl start k3s"
  else
    fix "Your cluster isn't made yet" "Run: task cluster:up"
  fi
elif ! kubectl config get-contexts alex >/dev/null 2>&1; then
  fix "k3s is running, but ~/.kube/config has no alex context" "Run: task cluster:up"
else
  ok "k3s is running"
  if kubectl --context admin get nodes --no-headers 2>/dev/null | grep -q ' Ready '; then
    ok "Your node is Ready"
  else
    fix "Your node is not Ready" "Wait a minute and check again. If it stays so: task cluster:up"
  fi
  if [ "$(kubectl config current-context 2>/dev/null)" = alex ]; then
    ok "kubectl acts as alex, in the namespace alex"
  else
    fix "kubectl's current context is $(kubectl config current-context 2>/dev/null), not alex" \
      "Run: kubectl config use-context alex"
  fi
  if kubectl --context alex auth can-i create deployments >/dev/null 2>&1; then
    ok "alex may create workloads in the namespace alex"
  else
    fix "alex may not create workloads: its access is missing" "Run: task cluster:up"
  fi
  if kubectl --context admin get storageclass local-path >/dev/null 2>&1; then
    ok "The local-path StorageClass is there"
  else
    fix "The local-path StorageClass is missing" "Run: task cluster:up"
  fi
  if kubectl --context admin top node >/dev/null 2>&1; then
    ok "metrics-server answers kubectl top"
  else
    note "kubectl top doesn't answer yet. metrics-server needs a minute after k3s starts"
  fi
  # Traefik answers an unknown host with its own 404.
  if [ "$(curl -s -m 5 -o /dev/null -w '%{http_code}' http://127.0.0.1/ 2>/dev/null)" = 404 ]; then
    ok "Traefik answers on port 80"
  else
    fix "Nothing answers on port 80, where Traefik should" "Run: task cluster:up"
  fi
fi

echo
if [ "$fixes" -eq 0 ]; then
  echo "All set. Start with Session 1: curriculum/sessions/session-01.md"
  exit 0
fi
if [ "$fixes" -eq 1 ]; then
  echo "1 thing to fix. Fix it, then run task check again."
else
  echo "$fixes things to fix. Fix them in order, then run task check again."
fi
exit 1
