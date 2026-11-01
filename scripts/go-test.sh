#!/usr/bin/env bash
# Seam 2: runs the Go tests for every Clusterboard component that has a go.mod,
# with the race detector on and a coverage figure per package.
set -euo pipefail

shopt -s nullglob
modules=(app/*/go.mod)

if [ ${#modules[@]} -eq 0 ]; then
  echo "seam2: FAIL: no Go modules under app/" >&2
  exit 1
fi

# Db's image from app/compose.yaml, digest and all, for the tests to run against.
DB_IMAGE="$(awk '/^  db:$/ { found = 1; next } found && /^  [^ ]/ { exit } found && $1 == "image:" { print $2; exit }' app/compose.yaml)"
if [ -z "$DB_IMAGE" ]; then
  echo "seam2: FAIL: no image for db in app/compose.yaml" >&2
  exit 1
fi
export DB_IMAGE
echo "seam2: Db is $DB_IMAGE"

for mod in "${modules[@]}"; do
  dir="$(dirname "$mod")"
  echo "seam2: go test in $dir"
  (cd "$dir" && go test -race -cover ./...)
done
