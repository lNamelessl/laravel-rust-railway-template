# Image for a Laravel Rust application on Railway.
#
#   assets   Node installs the frontend dependencies and builds them into public/build
#   deps     Cargo compiles the dependencies on their own, from the manifests only
#   build    Cargo compiles the application against the already compiled dependencies
#   runtime  Alpine with the binary, public/, resources/, storage/, and entrypoint.sh
#
# The dependencies are a layer of their own. A change to the application's source
# recompiles only the application, which takes well under a minute, and leaves that
# layer untouched; a fresh build compiles everything, which takes several minutes.
# Cargo steps print the time and memory they used at the end of the build log.
#
# Base images are pinned by digest. Each digest is the multi-architecture index
# of the tag named beside it, as published on Docker Hub on 2026-12-12.
#
#   node:24.24-alpine3.24     sha256:0a86784c21bbebb1d901d01fcfb06659da580c0d7e81a712d93e4fa2fb3a89f0
#   rust:1.100.1-alpine3.24   sha256:18f976945a72e7862f00f6aa3b3c96e4abb0db4316dbb098498b0eb1b936c915
#   alpine:3.24.4             sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf

# ---- Stage 1: frontend assets ------------------------------------------------
FROM node:24.24-alpine3.24@sha256:0a86784c21bbebb1d901d01fcfb06659da580c0d7e81a712d93e4fa2fb3a89f0 AS assets

WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci --audit false

COPY vite.config.ts tsconfig.json ./
COPY resources ./resources
COPY public ./public
RUN npm run build

# ---- Stage 2: dependencies ---------------------------------------------------
# The dependencies are compiled from the manifests alone. This layer is rebuilt only
# when Cargo.toml or Cargo.lock changes, not when the application's source does.
FROM rust:1.100.1-alpine3.24@sha256:18f976945a72e7862f00f6aa3b3c96e4abb0db4316dbb098498b0eb1b936c915 AS deps

# musl-dev for the C code that ring, the bundled SQLite and mimalloc compile. tzdata
# because the application checks its schedule while it starts, and that needs a time
# zone database.
RUN apk add --no-cache musl-dev tzdata

WORKDIR /app

ENV CARGO_INCREMENTAL=0

COPY --chmod=755 build-metrics.sh /usr/local/bin/build-metrics
COPY Cargo.toml Cargo.lock ./

# Stand-ins for the application's own targets. Cargo reads them to load the manifest,
# and everything they depend on is compiled and kept in this layer.
RUN mkdir -p src \
    && printf 'pub fn dependency_layer() {}\n' > src/lib.rs \
    && printf 'fn main() {}\n' > src/main.rs \
    && printf 'fn main() {}\n' > build.rs

RUN build-metrics dependencies cargo build --release --locked

# ---- Stage 3: application binary ----------------------------------------------
FROM deps AS build

COPY . .
COPY --from=assets /app/public/build ./public/build

# touch: the stand-ins were built in the previous layer, and Cargo decides by timestamp
# whether a file of the application itself changed.
RUN set -eu; \
    touch src/lib.rs src/main.rs build.rs; \
    build-metrics application cargo build --release --locked; \
    ./target/release/laravel-rust-skeleton --help | grep -q "migrate"; \
    mkdir -p /out; \
    mv target/release/laravel-rust-skeleton /out/app

# ---- Stage 4: runtime --------------------------------------------------------
FROM alpine:3.24.4@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf

# ca-certificates for outbound TLS, tzdata because the application needs a time zone
# database to start, su-exec so the entrypoint can hand a mounted volume to the app
# user and continue as that user.
RUN apk add --no-cache ca-certificates tzdata su-exec \
    && adduser -D -u 10001 -h /app app

WORKDIR /app

COPY --from=build /out/app ./app
COPY --chmod=755 entrypoint.sh ./entrypoint.sh
COPY --from=build --chown=app:app /app/public ./public
COPY --from=build --chown=app:app /app/resources ./resources
COPY --from=build --chown=app:app /app/storage ./storage

# Settings that are the same in every deployment are baked in. Everything that
# differs per deployment (APP_KEY, APP_URL, DATABASE_URL) comes from Railway.
ENV APP_ENV=production \
    APP_DEBUG=false \
    SERVER_HOST=0.0.0.0 \
    SESSION_DRIVER=database \
    CACHE_STORE=database \
    QUEUE_CONNECTION=database \
    LOG_CHANNEL=stderr \
    STARTER_DEMO=true

# The container starts as root only so entrypoint.sh can prepare a mounted
# volume. The application itself always runs as the app user.
CMD ["/app/entrypoint.sh", "web"]
