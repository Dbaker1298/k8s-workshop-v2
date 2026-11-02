# Build stage: the Go toolchain compiles a static binary, then is thrown away.
# Matches the toolchain pinned in go.mod. The build stage runs on the building
# machine's own platform and cross-compiles for the image's, so one build makes
# images for amd64 nodes and for an arm64 compose VM without emulating either.
FROM --platform=$BUILDPLATFORM golang:1.27.3-alpine@sha256:d200d2dd76b03a99b52651fd1325aff7dcd35422c35c01bac56571b0507f3deb AS build
WORKDIR /src

# Dependencies first, so editing source does not re-download them.
COPY go.mod go.sum ./
RUN go mod download

COPY *.go ./
# The version comes from outside the source, so one codebase builds v1.0.0 and v2.0.0.
ARG VERSION=dev
ARG TARGETOS TARGETARCH
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -trimpath -ldflags "-s -w -X main.version=${VERSION}" -o /out/worker .

# Final stage: nothing but the binary. No shell, no package manager, and no EXPOSE:
# Worker listens on nothing.
FROM scratch
COPY --from=build /out/worker /worker
USER 65532:65532
ENTRYPOINT ["/worker"]
