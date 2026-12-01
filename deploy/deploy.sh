#!/usr/bin/env bash
# Actualiza DEUNA en el VPS: trae el código, reconstruye y reinicia sin perder datos.
#   ./deploy/deploy.sh            construye las imágenes en el servidor (requiere ≥ 4 GB de RAM
#                                  para compilar Flutter web; con menos, usá --pull)
#   ./deploy/deploy.sh --pull     usa imágenes ya construidas en GitHub Actions (GHCR)
set -euo pipefail
cd "$(dirname "$0")"

if [[ ! -f .env ]]; then
  echo "Falta deploy/.env (copiá .env.example y completalo)." >&2
  exit 1
fi

git -C .. pull --ff-only

if [[ "${1:-}" == "--pull" ]]; then
  docker compose pull api web
  docker compose up -d --no-build
else
  docker compose up -d --build
fi

docker image prune -f >/dev/null
echo "Esperando a la API..."
for _ in $(seq 1 60); do
  if docker compose exec -T api bash -c 'exec 3<>/dev/tcp/127.0.0.1/8080' 2>/dev/null; then
    break
  fi
  sleep 2
done
docker compose ps
domain=$(grep -E '^DEUNA_DOMAIN=' .env | cut -d= -f2)
echo "Listo. Verificá: https://${domain}/actuator/health"
