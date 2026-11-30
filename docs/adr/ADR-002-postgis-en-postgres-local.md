# ADR-002: Búsqueda geográfica — Haversine ahora, PostGIS después

- Estado: Aceptado (2026-11-16), **revisado el 2026-11-30**

## Contexto

La búsqueda de establecimientos cercanos estaba planeada sobre PostGIS. El PostgreSQL 17 local
no tiene PostGIS, no hay Docker, y se necesitaba una demo funcional sin esperar instalaciones.

## Decisión (revisada)

1. **Hoy:** latitud/longitud en `double precision` y distancia con la fórmula de Haversine en
   SQL (`BusinessQueryService`). Con decenas o pocos cientos de negocios es exacto y rápido.
2. **Demo y pruebas sin instalar nada:** PostgreSQL 17 embebido (`io.zonky.test:embedded-postgres`)
   en el perfil `demo` y en las pruebas de integración. Las migraciones son las mismas que en
   producción.
3. **Después (pendiente):** al instalar PostGIS, una migración nueva agrega
   `location geography(Point, 4326)` calculada desde latitud/longitud, con índice GiST, y la
   consulta pasa a `ST_DWithin`/`ST_Distance`. La API no cambia.

## Cuándo migrar a PostGIS

Cuando haya más de ~1.000 negocios activos, o se necesiten polígonos (zonas de cobertura de
lavacar o talleres a domicilio).

## Consecuencias

- `backend/db/setup-local.sql` sigue creando PostGIS para quien lo tenga instalado; la app no lo
  usa todavía.
- `btree_gist` sí se usa (restricción anti-doble-reserva) y es *trusted*: no requiere superusuario.
