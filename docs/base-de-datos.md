# Base de datos local

## 1. Instalar PostGIS en PostgreSQL 17 (una sola vez)

Opción A — **Stack Builder** (viene con el instalador de PostgreSQL):
1. Abrir *Application Stack Builder*, elegir la instancia PostgreSQL 17.
2. *Spatial Extensions* → *PostGIS 3.x Bundle for PostgreSQL 17* → instalar (puede pedir
   reiniciar el servicio).

Opción B — Instalador directo desde https://postgis.net/windows_downloads/ (mismo bundle).

Verificar (sin crear nada todavía):

```powershell
Get-ChildItem "C:\Program Files\PostgreSQL\17\share\extension\postgis.control"
```

## 2. Crear rol y bases

```powershell
& "C:\Program Files\PostgreSQL\17\bin\psql.exe" -U postgres -v deuna_password='UNA_CLAVE_LOCAL' -f backend\db\setup-local.sql
```

El script es idempotente y crea:

| Objeto | Detalle |
|---|---|
| Rol `deuna` | Login, sin superusuario; dueño de las bases |
| Base `deuna` | Desarrollo |
| Base `deuna_test` | Pruebas de integración |
| Extensión `postgis` | En ambas bases |

Si PostGIS no está instalado, el script falla en `CREATE EXTENSION` con un mensaje claro: volver al paso 1.

## 3. Variables de entorno

Ver `backend/.env.example`. Mínimo para arrancar: `DEUNA_DB_PASSWORD` (la clave del paso 2).

## 4. Migraciones

Flyway corre al arrancar la API. Archivos en `backend/src/main/resources/db/migration/`,
nombrados `V<n>__descripcion.sql`. Nunca se edita una migración ya aplicada: se agrega otra.
`spring.jpa.hibernate.ddl-auto=validate` hace que la API no arranque si una entidad no coincide con el esquema.

## 5. Pruebas de integración

```powershell
$env:DEUNA_DB_PASSWORD = "UNA_CLAVE_LOCAL"
$env:DEUNA_DB_TESTS = "true"
cd backend; .\mvnw.cmd test
```

Sin `DEUNA_DB_TESTS`, las pruebas que necesitan base se omiten (no fallan) para que
`mvnw test` sirva en cualquier máquina. Pendiente: Testcontainers cuando haya Docker.
