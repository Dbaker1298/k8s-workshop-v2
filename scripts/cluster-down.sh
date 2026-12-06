#!/usr/bin/env bash
# Removes the cluster `task cluster:up` made: k3s, everything running on it, its
# data (Db's volume included), and the kubeconfig it wrote. Docker, its images,
# and your clone are untouched. A kubeconfig moved aside to
# ~/.kube/config.before-k8s-workshop is put back.
#
# ~/.kube/config is removed only if `task cluster:up` wrote it: the SHA-256 of
# the alex token in it must match ~/.kube/k8s-workshop.sha256. Any other is left
# as it is.
#
# Run it from the clone: task cluster:down. It asks for your password, for sudo.
set -euo pipefail

kubeconfig="$HOME/.kube/config"
backup="$HOME/.kube/config.before-k8s-workshop"
marker="$HOME/.kube/k8s-workshop.sha256"

say() { printf 'cluster: %s\n' "$*"; }

token_hash() {
  local token
  token="$(KUBECONFIG="$1" kubectl config view --raw \
    -o jsonpath='{.users[?(@.name=="alex")].user.token}' 2>/dev/null || true)"
  [ -n "$token" ] && printf '%s' "$token" | sha256sum | cut -d' ' -f1
}
ours() { [ -f "$1" ] && [ -f "$marker" ] && [ "$(token_hash "$1")" = "$(cat "$marker")" ]; }

if [ -x /usr/local/bin/k3s-uninstall.sh ]; then
  say "uninstalling k3s and deleting its data"
  sudo /usr/local/bin/k3s-uninstall.sh >/dev/null 2>&1
else
  say "k3s is not installed"
fi

if ours "$kubeconfig"; then
  rm -f "$kubeconfig"
  say "removed $kubeconfig"
elif [ -f "$kubeconfig" ]; then
  say "left $kubeconfig as it is: task cluster:up didn't write it"
fi
rm -f "$marker"
if [ -f "$backup" ] && [ ! -f "$kubeconfig" ]; then
  mv "$backup" "$kubeconfig"
  say "put your earlier kubeconfig back"
fi
say "done. Make it again with: task cluster:up"
