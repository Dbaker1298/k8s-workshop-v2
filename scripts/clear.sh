#!/usr/bin/env bash
# Clears Clusterboard from your namespace, alex: every object Sessions 2 to 4
# make, including Db's claim, and with it Db's data. Then its events, so the
# next thing you break has events of its own.
#
# It deletes by name, never with --all: the namespace also holds the Secret
# student-token, the credential behind your kubeconfig. Delete that, and
# task cluster:up makes it again.
#
# Run it from the clone: task clear.
set -euo pipefail

kubectl delete --ignore-not-found --wait=true \
  deployment/api deployment/web deployment/worker deployment/db \
  service/api service/web service/db service/web-lb \
  ingress/clusterboard \
  configmap/clusterboard \
  secret/db \
  persistentvolumeclaim/db-data
kubectl delete events --all >/dev/null

left="$(kubectl get deployments,services,persistentvolumeclaims,ingresses -o name)"
if [ -n "$left" ]; then
  printf 'clear: these are still in your namespace, and not the course'"'"'s:\n%s\n' "$left"
else
  echo "clear: your namespace is empty, but for student-token"
fi
