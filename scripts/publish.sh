#!/usr/bin/env bash
# Builds Clusterboard's three images and pushes them to a Docker Hub repository, each
# for amd64 (the cluster nodes) and arm64 (a compose VM may be either), then checks
# that every tag can be pulled without logging in.
#
# Usage: scripts/publish.sh
#        IMAGE_REPO=you/k8s-workshop VERSIONS=v1.0.0 scripts/publish.sh
#
# IMAGE_REPO defaults to platform1298/k8s-workshop, the fallback every student can
# pull from, and VERSIONS to "v1.0.0 v2.0.0". Tags are COMPONENT-VERSION, such as
# api-v1.0.0. A tag already in the repository is left alone, because a tag someone
# may have deployed must go on meaning the same image; REPUBLISH=1 overwrites it
# anyway. Nothing is ever tagged latest. Log in first with `docker login`.
set -euo pipefail

repo="${IMAGE_REPO:-platform1298/k8s-workshop}"
read -ra versions <<<"${VERSIONS:-v1.0.0 v2.0.0}"
components=(api web worker)
platforms=(linux/amd64 linux/arm64)
builder=clusterboard-publish

fail() {
  echo "publish: FAIL: $*" >&2
  exit 1
}

for version in "${versions[@]}"; do
  [[ "$version" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "'$version' is not a version like v1.0.0"
done

# An empty Docker config holds no login, so commands run with it ask the registry
# what an anonymous student would get. They use buildx imagetools rather than
# docker manifest, which can hang for minutes on a multi-platform tag.
anonymous_config="$(mktemp -d)"
trap 'rm -rf "$anonymous_config"' EXIT
anonymous() {
  DOCKER_CONFIG="$anonymous_config" docker "$@"
}

# Pushing one tag for two platforms needs BuildKit running in a container: Docker's
# own builder keeps one platform per image. A builder made before the pinned BuildKit
# was last bumped still runs the old one, so it is replaced.
buildkit="$(scripts/tool-image.sh buildkit)"
if ! docker buildx inspect "$builder" 2>/dev/null | grep -qF "image=\"$buildkit\""; then
  docker buildx rm "$builder" >/dev/null 2>&1 || true
  echo "publish: creating the $builder builder with $buildkit"
  docker buildx create --name "$builder" --driver docker-container \
    --driver-opt "image=$buildkit" >/dev/null
fi

# Succeeds if a tag is published, fails if the registry says it is not, and stops
# the script on any other answer. A rate limit or a network error must never read
# as "not published", or the tag would be pushed over.
is_published() {
  local out
  if out="$(anonymous buildx imagetools inspect --raw "$1" 2>&1)"; then
    return 0
  fi
  grep -q ': not found$' <<<"$out" && return 1
  fail "could not tell whether $1 is published: $out"
}

refs=()
for version in "${versions[@]}"; do
  for component in "${components[@]}"; do
    ref="$repo:$component-$version"
    refs+=("$ref")
    if [ "${REPUBLISH:-}" != 1 ] && is_published "$ref"; then
      echo "publish: $ref is already published, leaving it alone"
      continue
    fi
    echo "publish: building and pushing $ref"
    docker buildx build --builder "$builder" \
      --platform "$(IFS=,; echo "${platforms[*]}")" \
      --build-arg "VERSION=$version" \
      --tag "$ref" --push \
      "app/$component"
  done
done

# Prints the platforms a published tag has an image for, one per line.
published_platforms() {
  anonymous buildx imagetools inspect --raw "$1" | python3 -c '
import json, sys
for m in json.load(sys.stdin).get("manifests", []):
    p = m["platform"]
    print(p["os"] + "/" + p["architecture"])'
}

echo "publish: checking every tag pulls without logging in"
for ref in "${refs[@]}"; do
  have="$(published_platforms "$ref")" || fail "$ref cannot be pulled anonymously"
  for platform in "${platforms[@]}"; do
    grep -qx "$platform" <<<"$have" || fail "$ref has no image for $platform"
  done
  echo "publish: ok: $ref ($(paste -sd ' ' <<<"$(grep -v unknown <<<"$have")"))"
done
if is_published "$repo:latest"; then
  fail "$repo:latest exists; delete it on Docker Hub, since nothing should pull it"
fi
echo "publish: ok: $repo has no latest tag"
