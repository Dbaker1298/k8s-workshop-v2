# Build stage: Node compiles the React source into static files, then is thrown away.
# Static files are the same on every platform, so this stage runs on the building
# machine's own platform, and only the final stage differs between amd64 and arm64.
FROM --platform=$BUILDPLATFORM node:26-alpine@sha256:6bd9ab43c0ec0190ca7b2d193906cb8b7edf6e7f4afa43ddeccd6452710bffb5 AS build
WORKDIR /src

# Dependencies first, so editing source does not reinstall them.
COPY package.json package-lock.json .npmrc ./
RUN npm ci --no-audit --no-fund

COPY index.html tsconfig.json vite.config.ts ./
COPY src ./src
# The version comes from outside the source, so one codebase builds v1.0.0 and v2.0.0.
ARG VERSION=dev
RUN VITE_VERSION=${VERSION} npm run build

# Final stage: nginx and the static files, running as a non-root user.
FROM nginxinc/nginx-unprivileged:1.31.7-alpine@sha256:b5047b9b76845eac124358373c6852377c52e4b05834a47647e955dd91cb8f1e

# Where API is comes from the environment at startup, never from the image, so the
# same image runs under compose and under Kubernetes.
ENV NGINX_ENTRYPOINT_LOCAL_RESOLVERS=1
COPY nginx/05-api-url.envsh /docker-entrypoint.d/
COPY nginx/default.conf.template /etc/nginx/templates/
COPY --from=build /src/dist /usr/share/nginx/html
EXPOSE 8080
