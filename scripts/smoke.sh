#!/usr/bin/env bash
# Seam 1: the smoke test. Brings the compose stack up, checks Clusterboard over
# HTTP as a black box, then tears it down including named volumes.
#
# It runs as its own compose project on its own port, so it never touches a stack
# you already have running with `task up`. Everything goes through Web, the one
# compose service with a published port, as it does in a browser.
set -euo pipefail

compose_file="${COMPOSE_FILE:-app/compose.yaml}"

if [ ! -f "$compose_file" ]; then
  echo "seam1: FAIL: no $compose_file" >&2
  exit 1
fi

# The stack's configuration, supplied the way a developer's app/.env would.
export NODE_NAME="${NODE_NAME:-$(hostname)}"
export POSTGRES_PASSWORD="${POSTGRES_PASSWORD:-$(openssl rand -hex 16)}"
export WEB_PORT="${SMOKE_WEB_PORT:-18000}"
# Worker writes a heartbeat every second here, so they catch up without long waits.
export WORKER_INTERVAL=1s
expected_version="${API_VERSION:-v1.0.0}"
expected_worker_version="${WORKER_VERSION:-v1.0.0}"
expected_web_version="${WEB_VERSION:-v1.0.0}"
web="http://localhost:$WEB_PORT"

# A headless browser renders the dashboard, because Web's page is empty until its
# JavaScript has asked API who is serving.
browser_image="$(scripts/tool-image.sh browser)"

compose() {
  docker compose -f "$compose_file" -p clusterboard-smoke "$@"
}

teardown() {
  compose down --volumes --remove-orphans >/dev/null 2>&1 || true
}
trap teardown EXIT

fail() {
  echo "seam1: FAIL: $*" >&2
  compose logs --no-color >&2 || true
  exit 1
}

# API has no published port, so its health is asked from inside Web, by its compose
# service name. With API scaled, that asks whichever container DNS picks.
wait_healthy() {
  wait_for Web curl -fsS "$web/healthz"
  wait_for API compose exec -T web wget -q -O /dev/null http://api:8080/healthz
}

# Runs a command every second until it succeeds, for at most 60s.
wait_for() {
  local name="$1"
  shift
  for _ in $(seq 60); do
    if "$@" >/dev/null 2>&1; then
      return 0
    fi
    sleep 1
  done
  fail "$name was not ready within 60s"
}

# Under compose, served-by names an API container rather than a replica: its
# hostname, which Docker sets to the short container ID.
api_containers() {
  compose ps -q api | cut -c1-12 | sort
}

worker_container() {
  compose ps -q worker | cut -c1-12
}

# Prints one field of a JSON document read from stdin, e.g. served_by.node, or
# heartbeats.0.replica for the first element of a list.
field() {
  python3 -c '
import json, sys
value = json.load(sys.stdin)
for key in sys.argv[1].split("."):
    value = value[int(key)] if isinstance(value, list) else value[key]
print(value)' "$1"
}

get_served_by() {
  curl -fsS "$web/api/served-by" || fail "GET $web/api/served-by failed"
}

get_heartbeats() {
  curl -fsS "$web/api/heartbeats" || fail "GET $web/api/heartbeats failed"
}

# Prints the dashboard as the browser sees it once its JavaScript has run. The
# browser joins the stack's network and asks for Web by its compose service name.
render_dashboard() {
  local network
  network="$(docker inspect -f '{{range $name, $_ := .NetworkSettings.Networks}}{{$name}}{{end}}' "$(compose ps -q web)")"
  docker run --rm --network "$network" "$browser_image" \
    --no-sandbox --dump-dom --virtual-time-budget=10000 http://web:8080/ 2>/dev/null ||
    fail "the browser could not render the dashboard"
}

# Prints the text of the dashboard element marked data-field=NAME, read from stdin.
dom_field() {
  python3 -c '
import sys
from html.parser import HTMLParser

class Field(HTMLParser):
    def __init__(self, name):
        super().__init__()
        self.name, self.depth, self.text = name, 0, ""
    def handle_starttag(self, tag, attrs):
        if self.depth:
            self.depth += 1
        elif ("data-field", self.name) in attrs:
            self.depth = 1
    def handle_endtag(self, tag):
        if self.depth:
            self.depth -= 1
    def handle_data(self, data):
        if self.depth:
            self.text += data

parser = Field(sys.argv[1])
parser.feed(sys.stdin.read())
print(parser.text.strip())' "$1"
}

expect() {
  local name="$1" got="$2" want="$3"
  [ "$got" = "$want" ] || fail "$name = '$got', want '$want'"
  echo "seam1: ok: $name = $got"
}

teardown
echo "seam1: starting the compose stack"
compose up -d --build
wait_healthy

container="$(api_containers)"

body="$(get_served_by)"
expect "served_by.replica" "$(field served_by.replica <<<"$body")" "$container"
expect "served_by.node" "$(field served_by.node <<<"$body")" "$NODE_NAME"
expect "served_by.version" "$(field served_by.version <<<"$body")" "$expected_version"
expect "hits after first request" "$(field hits <<<"$body")" 1

body="$(get_served_by)"
expect "hits after second request" "$(field hits <<<"$body")" 2

# Worker cannot be reached, so its heartbeats, read through API, are how to see it.
# compose ps lists only running containers, so a Worker that has exited would show
# no ports too. Check it is running before reading its ports.
echo "seam1: checking Worker runs and publishes no port"
[ -n "$(compose ps --status running -q worker)" ] || fail "Worker is not running"
expect "Worker's published ports" "$(compose ps worker --format '{{.Ports}}')" ""

echo "seam1: waiting for a heartbeat that counts both hits"
beats=""
for _ in $(seq 30); do
  beats="$(get_heartbeats)"
  [ "$(field heartbeats.0.hits_last_minute <<<"$beats" 2>/dev/null)" = 2 ] && break
  sleep 1
done
expect "heartbeat replica" "$(field heartbeats.0.replica <<<"$beats")" "$(worker_container)"
expect "heartbeat node" "$(field heartbeats.0.node <<<"$beats")" "$NODE_NAME"
expect "heartbeat version" "$(field heartbeats.0.version <<<"$beats")" "$expected_worker_version"
expect "heartbeat hits in the last minute" "$(field heartbeats.0.hits_last_minute <<<"$beats")" 2
expect "heartbeat API containers in the last minute" "$(field heartbeats.0.replicas_last_minute <<<"$beats")" 1

echo "seam1: restarting the compose stack"
compose restart
wait_healthy

body="$(get_served_by)"
expect "hits after restart" "$(field hits <<<"$body")" 3

# The dashboard lists the five newest heartbeats, so wait until there are five.
echo "seam1: waiting for five heartbeats"
for _ in $(seq 30); do
  [ "$(get_heartbeats | python3 -c 'import json, sys; print(len(json.load(sys.stdin)["heartbeats"]))')" = 5 ] && break
  sleep 1
done

echo "seam1: rendering the dashboard"
docker pull -q "$browser_image" >/dev/null
dom="$(render_dashboard)"
expect "dashboard replica" "$(dom_field replica <<<"$dom")" "$container"
expect "dashboard node" "$(dom_field node <<<"$dom")" "$NODE_NAME"
expect "dashboard version" "$(dom_field version <<<"$dom")" "$expected_version"
expect "dashboard Web version" "$(dom_field web-version <<<"$dom")" "$expected_web_version"
expect "dashboard hits" "$(dom_field hits <<<"$dom")" 4
expect "dashboard Worker replica" "$(dom_field worker-replica <<<"$dom")" "$(worker_container)"
expect "dashboard Worker node" "$(dom_field worker-node <<<"$dom")" "$NODE_NAME"
expect "dashboard Worker version" "$(dom_field worker-version <<<"$dom")" "$expected_worker_version"
expect "dashboard recent heartbeats" "$(grep -o 'data-field="heartbeat"' <<<"$dom" | wc -l)" 5
# The count moves with every heartbeat and every hit, so only its shape is checked here.
aggregate="$(dom_field hits-last-minute <<<"$dom")"
[[ "$aggregate" =~ ^[0-9]+$ ]] || fail "dashboard hits in the last minute = '$aggregate', want a count"
echo "seam1: ok: dashboard hits in the last minute = $aggregate"

# The Session 1 exercise: scale API and watch served-by rotate between containers.
# Web looks API up again every few seconds, so it finds the new ones by itself.
echo "seam1: scaling API to three containers"
compose up -d --no-recreate --scale api=3
wait_healthy
want="$(api_containers)"
seen=""
for _ in $(seq 60); do
  seen="$(printf '%s\n%s\n' "$seen" "$(field served_by.replica <<<"$(get_served_by)")" | grep . | sort -u)"
  [ "$seen" = "$want" ] && break
  sleep 0.5
done
expect "containers serving through Web" "$(paste -sd ' ' <<<"$seen")" "$(paste -sd ' ' <<<"$want")"

echo "seam1: stopping API to check the dashboard still explains itself"
compose stop api
dom="$(render_dashboard)"
grep -q "API unreachable" <<<"$dom" || fail "with API stopped the dashboard did not say so: $dom"
echo "seam1: ok: dashboard reports API unreachable"

echo "seam1: passed"
