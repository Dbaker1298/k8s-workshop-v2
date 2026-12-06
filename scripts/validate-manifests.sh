#!/usr/bin/env bash
# Static gate for the per-session Kubernetes manifests. Each directory is checked
# as the whole folder a student applies, in two ways:
#
#   - kubeconform checks every object against the Kubernetes schema, strictly, so
#     a misspelt or misplaced field fails rather than being silently dropped.
#   - kubectl runs a client-side dry-run of `kubectl apply -f <directory>/` against
#     a throwaway k3s API server, which catches YAML that does not parse and kinds
#     or API versions the cluster does not serve.
#
# Both use the Kubernetes version of the pinned k3s image, kept at the k3s
# `task cluster:up` installs (K3S_VERSION in scripts/cluster-up.sh). They can catch schema errors and typos; they cannot
# catch a selector mismatch, a pod that never starts, or a stranded
# PersistentVolumeClaim. Those are caught by running each session on a real cluster.
#
# Usage: scripts/validate-manifests.sh [directory...]
# With no directories, validates every directory under k8s/, skipping any that
# hold no manifests. Finding no manifests at all is a failure, not a pass.
set -euo pipefail

if [ "$#" -gt 0 ]; then
  candidates=("$@")
else
  mapfile -t candidates < <(find k8s -mindepth 1 -maxdepth 1 -type d | sort)
fi

dirs=()
for dir in "${candidates[@]}"; do
  if [ -z "$(find "$dir" -type f \( -name '*.yaml' -o -name '*.yml' \))" ]; then
    echo "validate: no manifests in $dir yet, skipping"
  else
    dirs+=("${dir%/}")
  fi
done

if [ ${#dirs[@]} -eq 0 ]; then
  echo "validate: FAIL: no manifests in ${candidates[*]:-k8s/}" >&2
  exit 1
fi

image="$(scripts/tool-image.sh k3s)"
# rancher/k3s:v1.37.1-k3s1@sha256:... is Kubernetes 1.37.1.
version="${image#*:v}"
version="${version%%-*}"

echo "validate: kubeconform against Kubernetes $version"
.bin/kubeconform -strict -summary -kubernetes-version "$version" "${dirs[@]}"

# k3s's API server alone: no agent means no kubelet and nothing privileged, and
# it starts in seconds. Each directory is mounted read-only at /manifests/<n>.
container="validate-manifests-$$"
mounts=()
for i in "${!dirs[@]}"; do
  mounts+=(-v "$(realpath "${dirs[$i]}"):/manifests/$i:ro")
done
trap 'docker rm -f "$container" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$container" "${mounts[@]}" "$image" server --disable-agent \
  --disable=traefik,metrics-server,local-storage,coredns,servicelb >/dev/null

api_ready() {
  docker exec "$container" kubectl get --raw /readyz >/dev/null 2>&1
}

echo "validate: waiting for the k3s API server"
for _ in $(seq 60); do
  api_ready && break
  sleep 1
done
if ! api_ready; then
  echo "validate: FAIL: the k3s API server was not ready within 60s" >&2
  docker logs --tail 50 "$container" >&2
  exit 1
fi

for i in "${!dirs[@]}"; do
  echo "validate: kubectl apply --dry-run=client -f ${dirs[$i]}/"
  docker exec "$container" kubectl apply --dry-run=client -f "/manifests/$i/"
done
