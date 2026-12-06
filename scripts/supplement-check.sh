#!/usr/bin/env bash
# Checks that an own VM is ready for the supplements, in plain words: one line per
# check, OK or FIX, and for each FIX the step of docs/supplement-setup.md that fixes
# it. It changes nothing, and needs no sudo. The supplements read cgroup paths
# as Docker and k3s lay them out under systemd, so it checks Docker's cgroup
# driver is systemd, and that the course's cluster is up.
#
# Run it from the clone: task supplement:check
set -uo pipefail

guide="docs/setup.md"
fixes=0

ok() { printf '  OK    %s\n' "$1"; }
fix() {
  printf '  FIX   %s\n        → %s\n' "$1" "$2"
  fixes=$((fixes + 1))
}
note() { printf '  NOTE  %s\n' "$1"; }

echo "Checking this machine for the supplements:"
echo

# Where are we? WSL's kernel names Microsoft in its release string.
if [ "$(uname -s)" != "Linux" ]; then
  fix "This is not Linux ($(uname -s)). The supplements need a Linux own VM." \
    "$guide: \"What you need\""
  echo
  echo "1 thing to fix."
  exit 1
fi
if grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; then
  where=wsl
  ok "Linux, under WSL"
else
  where=linux
  ok "Linux"
fi

# Root: the supplements need sudo.
if [ "$(id -u)" -eq 0 ] || id -nG | grep -qwE 'sudo|admin|wheel'; then
  ok "You can use sudo"
else
  fix "Your user is not allowed to use sudo, and the supplements need it." \
    "$guide: use an own VM where you are the administrator"
fi

# Docker: installed, running, reachable without sudo, Docker Engine not Desktop.
if ! command -v docker >/dev/null 2>&1; then
  fix "Docker is not installed." "$guide: \"Install Docker Engine\""
else
  info="$(docker info --format '{{.CgroupVersion}}|{{.CgroupDriver}}|{{.OperatingSystem}}' 2>&1)"
  case "$info" in
    *"permission denied"*)
      fix "Docker is running, but your user may not use it without sudo." \
        "$guide: \"Install Docker Engine\", its last two lines (usermod, then a new terminal)"
      ;;
    *"Cannot connect"* | *"failed to connect"* | *"Is the docker daemon running"*)
      if [ "$where" = wsl ]; then
        fix "Docker is installed but not running." "Run: sudo service docker start"
      else
        fix "Docker is installed but not running." "Run: sudo systemctl start docker"
      fi
      ;;
    *"Docker Desktop"*)
      fix "The docker command is talking to Docker Desktop, whose containers you cannot see from here." \
        "$guide: \"Install Docker Engine\", the note on Docker Desktop"
      ;;
    [12]"|"*)
      IFS='|' read -r cgroup driver _ <<<"$info"
      ok "Docker Engine is running, and you can use it without sudo"
      if [ "$cgroup" = 2 ]; then
        ok "cgroup v2"
      elif [ "$where" = wsl ]; then
        fix "This WSL uses cgroup v1, which the supplements do not cover." \
          "In PowerShell on Windows: wsl --update, then wsl --shutdown, then reopen Ubuntu"
      else
        fix "This Linux uses cgroup v1, which the supplements do not cover." \
          "$guide: \"What you need\" (Ubuntu 22.04 or later)"
      fi
      if [ "$driver" = systemd ]; then
        ok "Docker's cgroup driver is systemd"
      elif [ "$where" = wsl ]; then
        fix "Docker's cgroup driver is $driver: systemd is off in this WSL." \
          "$guide: \"WSL: 2. Update WSL, and give Ubuntu its share\""
      else
        fix "Docker's cgroup driver is $driver, not systemd, which the supplements' paths assume." \
          "$guide: \"Install Docker Engine\""
      fi
      ;;
    *)
      fix "Docker did not answer as expected: $info" "$guide: \"Install Docker Engine\""
      ;;
  esac
fi

# Task is running this, so it is installed; say so for the student's list.
ok "Task is installed"

# The clone, and whether it is behind GitHub. A fetch that cannot sign in fails
# rather than asking for a password.
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  ok "You are in a clone of the course repo"
  if timeout 30 env GIT_TERMINAL_PROMPT=0 git fetch --quiet origin main 2>/dev/null; then
    behind="$(git rev-list --count HEAD..origin/main)"
    if [ "$behind" -eq 0 ]; then
      ok "Your clone is up to date"
    else
      fix "Your clone is $behind commit(s) behind: there is newer material." "Run: git pull --ff-only"
    fi
  else
    note "Could not reach GitHub to see if your clone is up to date. Run: git pull --ff-only"
  fi
fi

# Clusterboard's API image, built under compose, which the Session 1 supplement uses.
if command -v docker >/dev/null 2>&1 && docker image inspect clusterboard:api-v1.0.0 >/dev/null 2>&1; then
  ok "Clusterboard's images are built"
else
  note "Clusterboard's images are not built yet. The Session 1 supplement's step 0 builds them."
fi

# The course's cluster, which the supplements from Session 2 on use as admin.
if ! command -v kubectl >/dev/null 2>&1; then
  fix "kubectl is not installed." "$guide: \"Install kubectl\""
elif kubectl --context admin get nodes --no-headers 2>/dev/null | grep -q ' Ready '; then
  ok "Your cluster is up, and the admin context reaches it"
else
  fix "Your cluster is not up, or there is no admin context." "Run: task cluster:up"
fi

echo
if [ "$fixes" -eq 0 ]; then
  echo "All set. Open the supplements with: task supplement:open"
  exit 0
fi
if [ "$fixes" -eq 1 ]; then
  echo "1 thing to fix. Fix it, then run task supplement:check again."
else
  echo "$fixes things to fix. Fix them in order, then run task supplement:check again."
fi
exit 1
