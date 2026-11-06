#!/usr/bin/env bash
# The Go quality gate, run for every Clusterboard component that has a go.mod:
# a build for each target platform, golangci-lint (govet, staticcheck, gosec,
# modernize, gofumpt and the rest of .golangci.yml), and govulncheck.
# The tools come from .bin, pinned by the modules under tools/ (`task tools`).
set -euo pipefail

bin="$PWD/.bin"
# The Student VM may be amd64 or arm64; the cluster nodes are amd64.
platforms=(linux/amd64 linux/arm64)

shopt -s nullglob
modules=(app/*/go.mod)

if [ ${#modules[@]} -eq 0 ]; then
  echo "lint: FAIL: no Go modules under app/" >&2
  exit 1
fi

out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT

for mod in "${modules[@]}"; do
  dir="$(dirname "$mod")"
  (
    cd "$dir"
    for platform in "${platforms[@]}"; do
      echo "lint: go build in $dir for $platform"
      # Built the way the Dockerfile builds it: static, no cgo.
      CGO_ENABLED=0 GOOS="${platform%/*}" GOARCH="${platform#*/}" go build -o "$out" ./...
    done
    echo "lint: golangci-lint in $dir"
    "$bin/golangci-lint" run ./...
    echo "lint: govulncheck in $dir"
    "$bin/govulncheck" ./...
  )
done
