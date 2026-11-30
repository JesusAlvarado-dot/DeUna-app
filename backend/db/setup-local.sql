-- Prepara PostgreSQL local para DEUNA. Idempotente: se puede ejecutar varias veces.
-- Requiere superusuario (postgres) porque PostGIS no es una extensión "trusted".
--
-- Uso (PowerShell, desde la raíz del repo):
--   & "C:\Program Files\PostgreSQL\17\bin\psql.exe" -U postgres -v deuna_password='UNA_CLAVE_LOCAL' -f backend\db\setup-local.sql
--
-- La clave que pases aquí es la que luego va en la variable DEUNA_DB_PASSWORD.

\set ON_ERROR_STOP on

\if :{?deuna_password}
\else
  \echo 'Falta la variable deuna_password. Ejecuta: psql -U postgres -v deuna_password=''<clave>'' -f backend/db/setup-local.sql'
  \quit 1
\endif

-- Rol de la aplicación (sin privilegios de superusuario).
SELECT format('CREATE ROLE deuna LOGIN PASSWORD %L', :'deuna_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'deuna')
\gexec

-- Bases de desarrollo y de pruebas.
SELECT 'CREATE DATABASE deuna OWNER deuna ENCODING ''UTF8'''
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'deuna')
\gexec

SELECT 'CREATE DATABASE deuna_test OWNER deuna ENCODING ''UTF8'''
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'deuna_test')
\gexec

-- PostGIS en ambas bases (falla aquí, y no en la app, si PostGIS no está instalado).
\connect deuna
CREATE EXTENSION IF NOT EXISTS postgis;
SELECT 'deuna: PostGIS ' || postgis_version() AS resultado;

\connect deuna_test
CREATE EXTENSION IF NOT EXISTS postgis;
SELECT 'deuna_test: PostGIS ' || postgis_version() AS resultado;
