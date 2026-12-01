# App web de DEUNA servida por Caddy (HTTPS automático) que además enruta /api a la API.
# Contexto de construcción: la raíz del repositorio.

# --- 1. Compilar Flutter web con la misma versión del proyecto (3.44.6) ---
FROM debian:bookworm-slim AS build
RUN apt-get update \
 && apt-get install -y --no-install-recommends git curl unzip xz-utils ca-certificates \
 && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch 3.44.6 https://github.com/flutter/flutter.git /opt/flutter
ENV PATH="/opt/flutter/bin:${PATH}" \
    FLUTTER_SUPPRESS_ANALYTICS=true
RUN flutter config --no-analytics --no-cli-animations && flutter precache --web
WORKDIR /app
COPY frontend/pubspec.yaml frontend/pubspec.lock ./
RUN flutter pub get
COPY frontend/ ./
# --no-web-resources-cdn: CanvasKit se sirve desde nuestro dominio, no desde gstatic.com.
RUN flutter build web --release --no-web-resources-cdn

# --- 2. Servir con Caddy ---
FROM caddy:2.10.2-alpine
COPY deploy/Caddyfile /etc/caddy/Caddyfile
COPY --from=build /app/build/web /srv/web
