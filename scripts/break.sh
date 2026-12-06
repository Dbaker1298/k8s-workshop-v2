#!/usr/bin/env bash
# Breaks Clusterboard in your namespace without telling you how, so you practise
# diagnosing a failure you did not cause. It acts as k3s's administrator, the
# context admin, as someone else on a shared cluster would.
#
#   warm-up   Breaks one running Deployment in place, DEPLOYMENT (api by
#             default), one of the two ways Session 2 taught, at random:
#               image-pull  the image's tag loses its last ".0", a tag that
#                           does not exist
#               crash-loop  NODE_NAME is removed (API and Worker only)
#   answer    Says what the last break was, once you have diagnosed it.
#
# Don't read further down this file before you have diagnosed a break: the
# answer is in it.
#
# Run it from the clone: task break:warm-up, then task break:answer.
set -euo pipefail

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/k8s-workshop"
state="$state_dir/last-break"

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

warm_up() {
  local deployment="${DEPLOYMENT:-api}" image failure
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

answer() {
  [ -f "$state" ] || die "nothing has been broken yet. Start with: task break:warm-up"
  say "$(cat "$state")"
}

case "${1:-}" in
  warm-up) warm_up ;;
  answer) answer ;;
  *) die "usage: $0 warm-up|answer" ;;
esac
