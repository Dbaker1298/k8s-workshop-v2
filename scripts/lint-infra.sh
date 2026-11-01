#!/usr/bin/env bash
# Lints everything that is neither Go nor Web source: the GitHub Actions workflows
# and Dependabot config (actionlint for correctness, zizmor for security), the shell
# scripts (shellcheck), and the Dockerfiles (hadolint).
#
# actionlint comes from .bin, pinned by tools/actionlint (`task tools`). The others
# are not Go, so they run as containers pinned in tools/images/compose.yaml.
set -euo pipefail

# Runs a tool's pinned image over the repository, read-only and offline.
run_pinned() {
  local image
  image="$(scripts/tool-image.sh "$1")"
  shift
  docker run --rm --network none -v "$PWD:/repo:ro" -w /repo "$image" "$@"
}

echo "lint: actionlint"
.bin/actionlint

echo "lint: zizmor"
run_pinned zizmor --offline --no-progress .

# .agents/ holds skills vendored from another repository and pinned by hash in
# skills-lock.json. They are linted where they are written, not here.
mapfile -t scripts < <(git ls-files '*.sh' '*.envsh' .githooks ':!.agents/')
echo "lint: shellcheck on ${#scripts[@]} scripts"
run_pinned shellcheck "${scripts[@]}"

mapfile -t dockerfiles < <(git ls-files '*Dockerfile')
echo "lint: hadolint on ${#dockerfiles[@]} Dockerfiles"
for dockerfile in "${dockerfiles[@]}"; do
  run_pinned hadolint hadolint "$dockerfile"
done
