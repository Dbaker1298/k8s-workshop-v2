#!/usr/bin/env bash
# Removes the cluster `task cluster:up` made: k3s, everything running on it, its
# data (Db's volume included), and the kubeconfig it wrote. Docker, its images,
# and your clone are untouched. A kubeconfig kept as
# ~/.kube/config.before-k8s-workshop is put back.
#
# Run it from the clone: task cluster:down. It asks for your password, for sudo.
set -euo pipefail

kubeconfig="$HOME/.kube/config"
backup="$HOME/.kube/config.before-k8s-workshop"

say() { printf 'cluster: %s\n' "$*"; }

if [ -x /usr/local/bin/k3s-uninstall.sh ]; then
  say "uninstalling k3s and deleting its data"
  sudo /usr/local/bin/k3s-uninstall.sh >/dev/null 2>&1
else
  say "k3s is not installed"
fi

if [ -f "$kubeconfig" ] && KUBECONFIG="$kubeconfig" kubectl config get-contexts alex >/dev/null 2>&1; then
  rm -f "$kubeconfig"
  say "removed $kubeconfig"
fi
if [ -f "$backup" ] && [ ! -f "$kubeconfig" ]; then
  mv "$backup" "$kubeconfig"
  say "put your earlier kubeconfig back"
fi
say "done. Make it again with: task cluster:up"
