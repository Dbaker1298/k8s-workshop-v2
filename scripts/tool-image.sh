#!/usr/bin/env bash
# Prints the pinned image for one of the tools in tools/images/compose.yaml.
# Usage: scripts/tool-image.sh shellcheck
set -euo pipefail

awk -v tool="$1" '
  $0 ~ "^  " tool ":$" { found = 1; next }
  found && $1 == "image:" { print $2; exit }
' tools/images/compose.yaml | grep . || {
  echo "tool-image: no image for '$1' in tools/images/compose.yaml" >&2
  exit 1
}
