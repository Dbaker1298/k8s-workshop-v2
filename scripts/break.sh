#!/usr/bin/env bash
# Breaks Clusterboard in your namespace without telling you how, so you practise
# diagnosing a failure you did not cause. It acts as k3s's administrator, the
# context admin, as someone else on a shared cluster would.
#
#   warm-up   Breaks one running Deployment in place, DEPLOYMENT, one of the two
#             ways Session 2 taught, at random. If your namespace has no
#             Clusterboard, it first deploys Session 3's, working, from
#             k8s/session-03-answers/, and DEPLOYMENT defaults to worker;
#             otherwise to api.
#   round     For Session 4's troubleshooting rounds: deploys Session 3's
#             Clusterboard into your empty namespace with one failure planted,
#             one you have not had yet, at random. FAILURE=<name> picks it.
#   answer    Says what the last break was, once you have diagnosed it.
#
# Don't read further down this file before you have diagnosed a break: the
# answer is in it.
#
# Run it from the clone: task break:warm-up, task break:round, task break:answer.
# The images are the course's fallback repository's; IMAGE_REPO=you/k8s-workshop
# uses yours.
set -euo pipefail

answers=k8s/session-03-answers
repo="${IMAGE_REPO:-platform1298/k8s-workshop}"
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/k8s-workshop"
state="$state_dir/last-break"
rounds="$state_dir/rounds-given"
failures=(image-pull config-key crash-loop readiness-path selector-mismatch pending-request oom-kill stranded-pvc)

say() { printf 'break: %s\n' "$*"; }
die() {
  printf 'break: %s\n' "$*" >&2
  exit 1
}
k() { kubectl --context admin --namespace alex "$@"; }

remember() {
  mkdir -p "$state_dir"
  printf '%s\n' "$1" >"$state"
}

announce() {
  say "something in your namespace is broken, and this won't say what."
  say "Climb the diagnostic ladder from the first rung: docs/diagnostic-ladder.md"
  say "Log the symptom, diagnosis, and fix. Then check with: task break:answer"
}

clusterboard_present() { [ -n "$(k get deployments -o name)" ]; }

# Copies Session 3's answers, with the images from $repo, into the directory $1.
stage() {
  local f
  for f in "$answers"/*.yaml; do
    sed "s|platform1298/k8s-workshop:|$repo:|" "$f" >"$1/$(basename "$f")"
  done
}

# Replaces the text $2 with $3 in the file $1, exactly once, or stops: a fault
# that did not land would be a round with nothing broken.
plant() {
  python3 - "$1" "$2" "$3" <<'EOF'
import sys
path, old, new = sys.argv[1:]
text = open(path).read()
if text.count(old) != 1:
    sys.exit(f"break: cannot plant: expected one {old!r} in {path}")
open(path, "w").write(text.replace(old, new))
EOF
}

# Applies a staged Clusterboard, with a new Secret for its new Db.
deploy() {
  k create secret generic db --from-literal=password="$(openssl rand -hex 16)" >/dev/null
  k apply -f "$1" >/dev/null
}

wait_for_db() {
  k rollout status deployment/db --timeout=3m >/dev/null ||
    die "Db did not start, so nothing was planted. Run task clear, then try again"
}

staged="$(mktemp -d)"
trap 'rm -rf "$staged"' EXIT

warm_up() {
  local deployment image failure d
  if ! clusterboard_present; then
    say "your namespace is empty: deploying Session 3's Clusterboard first"
    stage "$staged"
    deploy "$staged"
    for d in db api web worker; do
      k rollout status "deployment/$d" --timeout=3m >/dev/null ||
        die "Session 3's Clusterboard did not start. Run task clear, then try again"
    done
    deployment="${DEPLOYMENT:-worker}"
  else
    deployment="${DEPLOYMENT:-api}"
  fi
  case "$deployment" in
    api | worker | web) ;;
    *) die "warm-up breaks api, worker, or web, not $deployment" ;;
  esac
  k get deployment "$deployment" >/dev/null 2>&1 ||
    die "there is no Deployment $deployment in your namespace to break"
  image="$(k get deployment "$deployment" -o jsonpath='{.spec.template.spec.containers[0].image}')"

  # Web does not read NODE_NAME, so it can only lose its tag.
  if [ "$deployment" = web ] || [ $((RANDOM % 2)) -eq 0 ]; then
    failure="image-pull"
  else
    failure="crash-loop"
  fi

  case "$failure" in
    image-pull)
      [ "${image%.0}" != "$image" ] || die "$deployment's image, $image, has no tag ending .0 to break"
      k set image "deployment/$deployment" "$deployment=${image%.0}" >/dev/null
      remember "image-pull: $deployment's image tag was changed to ${image%.0}, a tag that does not exist. Found on the describe rung, in the pod's Events. Fixed with kubectl rollout undo deployment/$deployment."
      ;;
    crash-loop)
      k set env "deployment/$deployment" NODE_NAME- >/dev/null
      remember "crash-loop: NODE_NAME was removed from $deployment, so it exits at once. Found on the logs rung. Fixed with kubectl rollout undo deployment/$deployment."
      ;;
  esac
  announce
}

# Picks a failure not given yet, or starts the list again once all have been.
pick_failure() {
  local given="" left=() f
  [ -f "$rounds" ] && given="$(cat "$rounds")"
  for f in "${failures[@]}"; do
    grep -qx "$f" <<<"$given" || left+=("$f")
  done
  if [ "${#left[@]}" -eq 0 ]; then
    : >"$rounds"
    left=("${failures[@]}")
  fi
  printf '%s\n' "${left[RANDOM % ${#left[@]}]}"
}

round() {
  local failure="${FAILURE:-}" node cpus
  if clusterboard_present; then
    die "your namespace still has Clusterboard in it. Clear it first: task clear"
  fi
  [ -n "$failure" ] || failure="$(pick_failure)"
  printf '%s\n' "${failures[@]}" | grep -qx "$failure" ||
    die "no failure called $failure. Failures: ${failures[*]}"
  stage "$staged"

  case "$failure" in
    image-pull)
      plant "$staged/web.yaml" "$repo:web-v1.0.0" "$repo:web-v1.0"
      remember "image-pull: Web's image tag is web-v1.0, a tag that does not exist. Found on the describe rung, in Web's pod's Events. Fixed by setting the image to web-v1.0.0."
      ;;
    config-key)
      plant "$staged/worker.yaml" "key: WORKER_INTERVAL" "key: INTERVAL"
      remember "config-key: Worker reads its interval from the ConfigMap key INTERVAL, which does not exist: the key is WORKER_INTERVAL. Found on the describe rung, in Worker's pod's Events. Fixed by correcting the key in Worker's Deployment."
      ;;
    crash-loop)
      plant "$staged/worker.yaml" "            - name: PGDATABASE
              valueFrom:
                configMapKeyRef:
                  name: clusterboard
                  key: PGDATABASE" "            - name: PGDATABASE
              value: clusterbord"
      remember "crash-loop: Worker's PGDATABASE is written into its Deployment as clusterbord, misspelt, instead of read from the ConfigMap. Found on the logs rung: Worker names the database it cannot find. Fixed by reading PGDATABASE from the ConfigMap again."
      ;;
    readiness-path)
      plant "$staged/api.yaml" "          readinessProbe:
            httpGet:
              path: /healthz
              port: http" "          readinessProbe:
            httpGet:
              path: /healthz
              port: 80"
      remember "readiness-path: API's readiness probe asks port 80, where nothing listens, instead of API's port, http (8080). Found on the describe rung, in an API pod's Events. Fixed by pointing the probe at port http."
      ;;
    selector-mismatch)
      plant "$staged/api.yaml" "  selector:
    app: api
  ports:" "  selector:
    app: api-server
  ports:"
      remember "selector-mismatch: the api Kubernetes Service selects app: api-server, a label no pod carries. Found on the describe rung, on the Kubernetes Service: its Endpoints are empty. Fixed by setting its selector to app: api."
      ;;
    pending-request)
      # CPU, where Session 4's own exercise asks for memory: the same failure in a
      # form you have not seen. Four times what the node has, so it fits nowhere.
      cpus="$(kubectl --context admin get nodes -o jsonpath='{.items[0].status.capacity.cpu}')"
      plant "$staged/web.yaml" "          ports:
            - name: http
              containerPort: 8080" "          resources:
            requests:
              cpu: \"$((cpus * 4))\"
          ports:
            - name: http
              containerPort: 8080"
      remember "pending-request: Web requests $((cpus * 4)) CPUs, four times what your node has. Found on the describe rung, in Web's pod's Events: Insufficient cpu. Fixed by removing the request."
      ;;
    oom-kill | stranded-pvc) ;;
  esac

  say "round: deploying Clusterboard into your namespace"
  deploy "$staged"

  # Two failures need Db to have run first: its claim is pinned to a node only
  # once Db has started, and Db must create its data before it is starved.
  case "$failure" in
    oom-kill)
      wait_for_db
      k set resources deployment/db --requests=memory=16Mi --limits=memory=16Mi >/dev/null
      remember "oom-kill: Db's memory limit is 16Mi, too little for Postgres, so the kernel kills it as it starts. Found on the describe rung, in Db's Last State: OOMKilled. Fixed by removing Db's resources, or giving it enough."
      ;;
    stranded-pvc)
      wait_for_db
      node="$(k get pvc db-data -o jsonpath='{.metadata.annotations.volume\.kubernetes\.io/selected-node}')"
      [ -n "$node" ] || die "Db's claim names no node, so nothing was planted"
      k patch deployment db --patch "{\"spec\":{\"template\":{\"spec\":{\"affinity\":{\"nodeAffinity\":{\"requiredDuringSchedulingIgnoredDuringExecution\":{\"nodeSelectorTerms\":[{\"matchExpressions\":[{\"key\":\"kubernetes.io/hostname\",\"operator\":\"NotIn\",\"values\":[\"$node\"]}]}]}}}}}}}" >/dev/null
      remember "stranded-pvc: Db may run on any node but $node, where its data is, and there is no other. Found on the describe rung, in Db's pod's Events. Fixed by removing the node affinity from Db's Deployment."
      ;;
  esac

  mkdir -p "$state_dir"
  printf '%s\n' "$failure" >>"$rounds"
  announce
}

answer() {
  [ -f "$state" ] || die "nothing has been broken yet. Start with: task break:warm-up"
  say "$(cat "$state")"
}

case "${1:-}" in
  warm-up) warm_up ;;
  round) round ;;
  answer) answer ;;
  *) die "usage: $0 warm-up|round|answer" ;;
esac
