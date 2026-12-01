#!/usr/bin/env bash
# Restaura un respaldo de la base. BORRA los datos actuales: usalo solo ante una emergencia.
#   ./deploy/restore.sh deuna-20261201-0300.sql.gz
set -euo pipefail
cd "$(dirname "$0")"

file="${1:?Indicá el archivo de respaldo (ver: docker compose exec backup ls /backups)}"
read -r -p "Esto reemplaza TODOS los datos de producción con ${file}. Escribí RESTAURAR para seguir: " ok
[[ "$ok" == "RESTAURAR" ]] || { echo "Cancelado."; exit 1; }

docker compose stop api
docker compose exec -T db psql -U deuna -d postgres -c "DROP DATABASE IF EXISTS deuna WITH (FORCE);"
docker compose exec -T db psql -U deuna -d postgres -c "CREATE DATABASE deuna OWNER deuna;"
docker compose exec -T backup sh -c "gunzip -c /backups/${file}" | docker compose exec -T db psql -U deuna -d deuna
docker compose start api
echo "Restaurado ${file}."
