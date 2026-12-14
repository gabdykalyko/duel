# syntax=docker/dockerfile:1
# One image for duel.hokage.dev: the Rails API, with the built web clients in
# its public/ folder — the old web/ SPA at the root and the Expo app's web
# build under /app — so they, the API (under /api) and the WebSocket share
# one origin. See DEPLOY.md and lib/middleware/web_client.rb.
#
#   docker build -t duel .
#   docker run --rm -p 3000:3000 -e SECRET_KEY_BASE=... -e DATABASE_URL=... \
#     -e ALLOW_LOCAL_STORAGE=1 -e SOLID_QUEUE_IN_PUMA=true duel
#
# The jobs run inside Puma (SOLID_QUEUE_IN_PUMA, config/puma.rb). Should they
# ever need their own container, it is this image with `./bin/jobs`; only the
# web process runs db:prepare (bin/docker-entrypoint), so two processes
# starting at once cannot race on a migration.
#
# api/Dockerfile is the API-only image the superseded render.yaml points at.

# Matches api/.ruby-version. Declared before the first FROM so every stage sees it.
ARG RUBY_VERSION=3.3.11

# --- web client --------------------------------------------------------------
# Same major as .nvmrc, which CI and the developer machine use.
FROM node:22-slim AS web
WORKDIR /web
COPY web/package.json web/package-lock.json ./
RUN npm ci
COPY web/ ./
# The socket is same-origin here (/cable), so VITE_CABLE_URL stays unset.
RUN npm run build

# --- the app's web build (ADR 0001 in hokage-ops) -----------------------------
# The Expo app in mobile/, exported as static files (`web.output: "single"`,
# `experiments.baseUrl: "/app"` in app.json): no Node server at run time.
# Same origin as the API, so "/api" and the session cookie (lib/session.web.ts).
FROM node:22-slim AS app
WORKDIR /mobile
ENV CI=1 EXPO_NO_TELEMETRY=1 EXPO_PUBLIC_API_URL=/api
COPY mobile/package.json mobile/package-lock.json ./
RUN npm ci
COPY mobile/ ./
RUN npx expo export --platform web --output-dir dist

# --- Ruby base ---------------------------------------------------------------
FROM docker.io/library/ruby:$RUBY_VERSION-slim AS base

WORKDIR /rails

# libvips and a font with Cyrillic and Kazakh letters draw the shared match
# card (MatchCard); postgresql-client is for db:prepare's schema load.
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y curl libjemalloc2 libvips fonts-dejavu-core postgresql-client && \
    ln -s /usr/lib/$(uname -m)-linux-gnu/libjemalloc.so.2 /usr/local/lib/libjemalloc.so && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test" \
    LD_PRELOAD="/usr/local/lib/libjemalloc.so"

# --- gems and the app --------------------------------------------------------
FROM base AS build

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libpq-dev libyaml-dev pkg-config && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

COPY api/Gemfile api/Gemfile.lock ./
RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile -j 1 --gemfile

COPY api/ ./
RUN bundle exec bootsnap precompile -j 1 app/ lib/

# Propshaft's digested files (public/assets). Avo serves its own CSS and JS
# from /avo-assets. Production refuses to boot without a storage setting, so
# the build says local disk; nothing is stored here.
RUN SECRET_KEY_BASE_DUMMY=1 ALLOW_LOCAL_STORAGE=1 ./bin/rails assets:precompile

# --- runtime -----------------------------------------------------------------
FROM base

# The commit this image was built from: Sentry's release
# (config/initializers/sentry.rb). Passed as a build arg by whatever builds the
# image; empty is fine.
ARG SOURCE_COMMIT=""
ENV SOURCE_COMMIT=${SOURCE_COMMIT}

RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash

COPY --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --from=build /rails /rails
# The web client lands next to Avo's assets: Vite's files are content-hashed
# under assets/ too, and the names do not collide.
COPY --from=web /web/dist /rails/public
# The app's web build, served under /app (WebClient).
COPY --from=app /mobile/dist /rails/public/app

# storage/ is a volume in docker-compose.yaml (photos, with ALLOW_LOCAL_STORAGE).
RUN mkdir -p log storage tmp && chown -R rails:rails db log storage tmp
USER 1000:1000

ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# The health check is in docker-compose.yaml, on the web service.
EXPOSE 3000
CMD ["./bin/rails", "server"]
