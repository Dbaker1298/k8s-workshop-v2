#!/usr/bin/env bash
# Loads the parts of Session 3 you don't fill in the session: Db, Web, Worker,
# and the ConfigMap, from k8s/session-03-answers/, then removes the db and web
# Kubernetes Services' selectors, for you to set.
#
# It leaves api.yaml and the Secret alone: those are yours. A Deployment with an
# empty selector is refused, so the Deployments arrive whole. A Kubernetes
# Service with no selector is accepted and sends its traffic nowhere, so db and
# web arrive that way.
#
# Safe to run again: a Service whose selector it removes keeps no endpoints.
#
# Run it from the clone: task session-3:load. The images are the course's
# fallback repository's; IMAGE_REPO=you/k8s-workshop task session-3:load uses
# yours instead.
set -euo pipefail

answers=k8s/session-03-answers
repo="${IMAGE_REPO:-platform1298/k8s-workshop}"

say() { printf 'session-3-load: %s\n' "$*"; }

staged="$(mktemp -d)"
trap 'rm -rf "$staged"' EXIT
for f in configmap db web worker; do
  sed "s|platform1298/k8s-workshop:|$repo:|" "$answers/$f.yaml" >"$staged/$f.yaml"
done

say "applying Db, Web, Worker, and the ConfigMap, with images from $repo"
kubectl apply -f "$staged/"

for svc in db web; do
  if [ -n "$(kubectl get service "$svc" -o jsonpath='{.spec.selector}')" ]; then
    kubectl patch service "$svc" --type=json -p '[{"op":"remove","path":"/spec/selector"}]' >/dev/null
  fi
  # Kubernetes leaves the endpoints a selector found when the selector goes, so
  # a Service that had one would still send traffic: the Endpoints object, and
  # an EndpointSlice mirrored from it. alex may not delete them; the cluster's
  # administrator may.
  kubectl --context admin --namespace alex delete endpoints "$svc" \
    --ignore-not-found >/dev/null 2>&1
  kubectl --context admin --namespace alex delete endpointslices \
    -l kubernetes.io/service-name="$svc" --ignore-not-found >/dev/null
  say "service/$svc has no selector: set it with kubectl edit service $svc"
done
say "done. api.yaml and the Secret are still yours to apply."
