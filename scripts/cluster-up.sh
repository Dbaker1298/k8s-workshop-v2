#!/usr/bin/env bash
# Makes your own VM a one-node Kubernetes cluster with k3s, the way the course
# expects it, and points kubectl at it as `alex`. Safe to run again: it repairs
# what is missing and leaves what is right.
#
#   1. Copies cluster/k3s-config.yaml and cluster/traefik-config.yaml where k3s
#      reads them, then installs or restarts k3s at the pinned version.
#   2. Waits for the node, Traefik on ports 80 and 443, and metrics-server.
#   3. Applies the four objects of curriculum/sessions/session-2-rbac.yaml
#      labelled workshop/setup: the namespace alex and its student access.
#   4. Writes ~/.kube/config with two contexts, `admin` and `alex`, and makes
#      `alex` current. A kubeconfig there that this script didn't write is moved
#      aside first, to ~/.kube/config.before-k8s-workshop, and
#      `task cluster:down` puts it back.
#
# This script knows a kubeconfig is its own by the SHA-256 of the alex token in
# it, kept in ~/.kube/k8s-workshop.sha256, not by a context's name.
#
# Run it from the clone: task cluster:up. It asks for your password, for sudo.
set -euo pipefail

K3S_VERSION="v1.37.3+k3s1"
kubeconfig="$HOME/.kube/config"
backup="$HOME/.kube/config.before-k8s-workshop"
marker="$HOME/.kube/k8s-workshop.sha256"

say() { printf 'cluster: %s\n' "$*"; }
die() {
  printf 'cluster: FAIL: %s\n' "$*" >&2
  exit 1
}

# The SHA-256 of the alex user's token in the kubeconfig $1, or nothing.
token_hash() {
  local token
  token="$(KUBECONFIG="$1" kubectl config view --raw \
    -o jsonpath='{.users[?(@.name=="alex")].user.token}' 2>/dev/null || true)"
  [ -n "$token" ] && printf '%s' "$token" | sha256sum | cut -d' ' -f1
}
ours() { [ -f "$1" ] && [ -f "$marker" ] && [ "$(token_hash "$1")" = "$(cat "$marker")" ]; }

# k3s links its own kubectl into /usr/local/bin unless one is already on the
# PATH. That one ignores ~/.kube/config, so the alex context would never apply:
# the setup guide installs a kubectl first, and a leftover link is removed.
if [ -L /usr/local/bin/kubectl ] && [ "$(readlink -f /usr/local/bin/kubectl)" = /usr/local/bin/k3s ]; then
  say "removing the kubectl link an earlier k3s left, so your own kubectl is used"
  sudo rm /usr/local/bin/kubectl
  hash -r
fi
command -v kubectl >/dev/null 2>&1 || die "kubectl is not installed: docs/setup.md, \"Install kubectl\""

say "configuring k3s"
sudo install -D -m 644 cluster/k3s-config.yaml /etc/rancher/k3s/config.yaml
sudo install -D -m 644 cluster/traefik-config.yaml /var/lib/rancher/k3s/server/manifests/traefik-config.yaml

installed="$(k3s --version 2>/dev/null | awk 'NR == 1 {print $3}' || true)"
if [ "$installed" != "$K3S_VERSION" ]; then
  say "installing k3s $K3S_VERSION"
  curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="$K3S_VERSION" sh - >/dev/null
else
  say "k3s $K3S_VERSION is installed; restarting it to apply the configuration"
  sudo systemctl enable --now k3s >/dev/null 2>&1
  sudo systemctl restart k3s
fi

# Waits up to $1 seconds for the command after it to succeed.
wait_for() {
  local seconds="$1" what="$2"
  shift 2
  for _ in $(seq "$seconds"); do
    if "$@" >/dev/null 2>&1; then
      say "$what"
      return 0
    fi
    sleep 1
  done
  die "timed out waiting: $what"
}

# The admin kubeconfig is root's alone. Work from a copy only this user can read.
admin="$(mktemp)"
tmp="$(mktemp)"
trap 'rm -f "$admin" "$tmp"' EXIT
chmod 600 "$admin" "$tmp"
wait_for 60 "k3s has written its admin kubeconfig" sudo test -s /etc/rancher/k3s/k3s.yaml
# The copy is meant to be this user's file, so only the read runs as root.
# shellcheck disable=SC2024
sudo cat /etc/rancher/k3s/k3s.yaml >"$admin"

as_admin() { KUBECONFIG="$admin" kubectl "$@"; }
# Traefik on the node's network, listening on 80 and 443 (cluster/traefik-config.yaml).
traefik_field() { as_admin -n kube-system get deployment traefik -o jsonpath="$1"; }
traefik_port() { traefik_field "{.spec.template.spec.containers[0].ports[?(@.name==\"$1\")].containerPort}"; }
traefik_on_80_and_443() {
  [ "$(traefik_field '{.spec.template.spec.hostNetwork}')" = true ] &&
    [ "$(traefik_port web)" = 80 ] && [ "$(traefik_port websecure)" = 443 ]
}

wait_for 120 "the node is Ready" as_admin wait node --all --for=condition=Ready --timeout=1s
wait_for 180 "Traefik is configured for ports 80 and 443" traefik_on_80_and_443
wait_for 180 "Traefik is running" as_admin -n kube-system rollout status deployment/traefik --timeout=1s
wait_for 180 "metrics-server is running" as_admin -n kube-system rollout status deployment/metrics-server --timeout=1s

say "applying the namespace alex and its access"
as_admin apply -l workshop/setup=true -f curriculum/sessions/session-2-rbac.yaml >/dev/null
token_ready() { [ -n "$(as_admin -n alex get secret student-token -o jsonpath='{.data.token}')" ]; }
wait_for 30 "the student token is ready" token_ready
token="$(as_admin -n alex get secret student-token -o jsonpath='{.data.token}' | base64 -d)"

# Move a kubeconfig this script didn't write out of the way, never over another.
mkdir -p "$HOME/.kube"
if [ -f "$kubeconfig" ] && ! ours "$kubeconfig"; then
  aside="$backup"
  [ -e "$aside" ] && aside="$backup.$(date +%Y%m%d%H%M%S)"
  mv "$kubeconfig" "$aside"
  say "moved your earlier kubeconfig to $aside"
fi

cp "$admin" "$tmp"
{
  KUBECONFIG="$tmp" kubectl config rename-context default admin
  KUBECONFIG="$tmp" kubectl config set-credentials alex --token="$token"
  KUBECONFIG="$tmp" kubectl config set-context alex --cluster=default --user=alex --namespace=alex
  KUBECONFIG="$tmp" kubectl config use-context alex
} >/dev/null
install -m 600 "$tmp" "$kubeconfig"
token_hash "$kubeconfig" >"$marker"
say "wrote $kubeconfig: contexts admin and alex, alex current"

[ "$(kubectl auth whoami -o jsonpath='{.status.userInfo.username}')" = "system:serviceaccount:alex:student" ] ||
  die "kubectl does not act as alex. Is KUBECONFIG set in this shell? Run: unset KUBECONFIG"
say "ready. Check everything with: task check"
